-- Applications log (2026.12.11.01, Albert): a running list of every guild application GT sees,
-- with the application text, when they applied and what was done with it, plus accept, decline,
-- whisper, mail and blacklist from a right-click menu. It is a third view of the Recruit tab
-- (zones, scoreboard, applications), part of the Recruit module and its saved settings.
--
-- What the game gives an addon (ESOUIDocumentation.txt):
--   GetGuildFinderNumGuildApplications(guildId), GetGuildFinderGuildApplicationInfoAt(guildId, i)
--   = level, CP, alliance, class, @account, character, achievement points, application text;
--   GetGuildFinderGuildApplicationDuration(guildId, i) = seconds left before it expires.
--   There is no "applied at" time: every application lasts MAX_GUILD_APPLICATION_TIME_IN_DAYS,
--   so applied = expiry minus that (never later than when GT first saw it).
--   AcceptGuildApplication / DeclineGuildApplication work by list position, so every action
--   looks the person up by @account right before it runs.
--   Who accepted or declined comes from roster history (APPLICATION_ACCEPTED / _DECLINED), for
--   guilds ticked under "Guilds to get alerts from"; your own clicks are known at once.
--   Nothing tells an addon "withdrawn" for sure: an application that is gone early with no
--   accept or decline is called withdrawn, one gone at the end of its time expired.
-- 2026.12.14.06 (Albert): invites sent to people who whispered a keyword (Auto recruit's auto
-- invite, the lead's Invite link or row) are logged here too, as "Invited (whisper)" rows with
-- what they whispered. GetNumGuildInvitees / GetGuildInviteeInfo say whether the invite is still
-- open; the join makes it "Joined (invite)". Gone without a join = "No answer" (the game doesn't
-- tell an addon declined from cancelled).
-- Off on a new install. While off, nothing is registered and nothing is saved.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Recruit = GT:GetModule("recruit")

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

-- st codes -> words. Status is always a word, never color alone.
local STATUS = {
    p = { word = GetString(SI_FURYSGUILDTOOLSET_PENDING),     color = "FFC857" },
    a = { word = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED),    color = "5EE6A0" },
    d = { word = GetString(SI_FURYSGUILDTOOLSET_DECLINED),    color = "FF6B86" },
    b = { word = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED), color = "FF6B86" },
    w = { word = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWN),   color = "8A86B0" },
    x = { word = GetString(SI_FURYSGUILDTOOLSET_EXPIRED),     color = "8A86B0" },
    j = { word = GetString(SI_FURYSGUILDTOOLSET_JOINED_INVITE), color = "5CC2FF" },
    i = { word = GetString(SI_FURYSGUILDTOOLSET_INVITED), color = "FFC857" },   -- 2026.12.17.03: every invite you send, not only whisper ones
    n = { word = GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER), color = "8A86B0" },
    c = { word = GetString(SI_FURYSGUILDTOOLSET_INVITE_CANCELED), color = "8A86B0" },   -- 2026.12.17.05: you took the invite back
}
local SHOW = {
    { id = "pending", label = GetString(SI_FURYSGUILDTOOLSET_PENDING_FIRST) }, { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_NEWEST_FIRST) },
    { id = "p", label = GetString(SI_FURYSGUILDTOOLSET_PENDING) }, { id = "a", label = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED) }, { id = "d", label = GetString(SI_FURYSGUILDTOOLSET_DECLINED) },
    { id = "w", label = GetString(SI_FURYSGUILDTOOLSET_WITHDRAWN) }, { id = "x", label = GetString(SI_FURYSGUILDTOOLSET_EXPIRED) }, { id = "j", label = GetString(SI_FURYSGUILDTOOLSET_JOINED_INVITE) },
    { id = "i", label = GetString(SI_FURYSGUILDTOOLSET_INVITED) }, { id = "n", label = GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER) }, { id = "c", label = GetString(SI_FURYSGUILDTOOLSET_INVITE_CANCELED) },
}

local function Key(guildId, name) return guildId .. ":" .. zo_strlower(name) end
-- 2026.12.14.05: welcomes are for open, accepted and joined applications, not declined, withdrawn or expired.
local function WelcomeOK(r)
    return r ~= nil and (r.st == "p" or r.st == "a" or r.st == "j")
end
local function Life() return MAX_GUILD_APPLICATION_TIME_IN_DAYS * 86400 end
local function When(ts) return GT.Theme.OsDate("%b %d, %I:%M %p", ts) end

local function LevelText(r)
    if not (r.lv or r.cp) then return "-" end   -- whisper invites: the game gives no level
    if (r.cp or 0) > 0 then return string.format(GetString(SI_LIBFURY_W_CP_N), r.cp) end
    return GetString(SI_FURYSGUILDTOOLSET_LV) .. tostring(r.lv or "?")
end

local function StatusText(r, plain)
    local s = STATUS[r.st] or STATUS.p
    local text = s.word
    if r.st == "p" and r.exp then text = string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_TIME_LEFT), text, U.FormatDuration(r.exp - GetTimeStamp())) end
    if plain then return text end
    return "|c" .. s.color .. text .. "|r"
end

-- Switches ---------------------------------------------------------------------------

function Recruit:ListenApps()
    if self.sv.appLog then
        if self.appsListening then return end
        self.appsListening = true
        -- 2026.12.17.03: every invite you send (game menu, chat name menu, this addon). A hook
        -- can't be taken off, so it is set the first time the log is on; AppInvited checks the switch.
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
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_GUILD_INVITE_REMOVED, function(_, guildId) self:AppScan(guildId); self:AppChanged() end)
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
                EVENT_GUILD_FINDER_PROCESS_APPLICATION_RESPONSE, EVENT_GUILD_MEMBER_ADDED, EVENT_GUILD_INVITE_REMOVED, EVENT_PLAYER_ACTIVATED }) do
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
        if r.st ~= "p" and (r.done or r.seen or 0) < cutoff then self.sv.apps[key] = nil end
    end
end

-- Reading the game's list ------------------------------------------------------------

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
        if r.g == guildId and r.st == "p" and not here[key] and r.exp and r.exp + EXPIRED_SLACK < now then self:AppClose(r, now) end
    end
    if #new > 0 and self.sv.appChat and not self.appsQuiet then self:AppTell(guildId, new) end
    self:AppInvites(guildId, now)
end

-- 2026.12.14.06: a whisper invite you sent. An open application for them stays as it is.
-- 2026.12.17.03 (Albert: an invite from the game's own menu didn't show): every invite you send
-- is logged; text = what they whispered, nil for a plain invite (src "i").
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
function Recruit:AppInvites(guildId, now)
    local open
    for _, r in pairs(self.sv.apps) do
        if r.g == guildId and r.st == "i" then
            if U.IsMember(guildId, r.n) then
                r.st, r.done = "j", now
            elseif now - r.seen > INVITE_SETTLE then
                if not open then
                    open = {}
                    for i = 1, GetNumGuildInvitees(guildId) do
                        open[zo_strlower(U.NormalizeName(GetGuildInviteeInfo(guildId, i)))] = true
                    end
                end
                if not open[zo_strlower(r.n)] then r.st, r.done = "n", now end
            end
        end
    end
    -- 2026.12.17.09 (Albert: pending invites on the Recruit tab): every invite the game lists
    -- shows as Invited, also ones sent by other officers or before the log was on.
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
        if i > 3 then names[#names + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE), #list - 3) break end
        names[#names + 1] = string.format("%s (%s)", r.n, LevelText(r))
    end
    U.Tell("recruit", "imp", GetString(#list == 1 and SI_FURYSGUILDTOOLSET_NEW_TO_1_APPLICATION or SI_FURYSGUILDTOOLSET_NEW_TO_N_APPLICATIONS), U.GuildName(guildId),
        table.concat(names, ", "), Recruit.Link(GetString(SI_FURYSGUILDTOOLSET_SEE_APPLICATIONS), "apps", guildId, ""))
end

-- Outcomes ---------------------------------------------------------------------------

-- The answer to an accept or decline you sent (also a rescind, when the game sends one).
function Recruit:AppResponse(guildId, account, result)
    account = U.NormalizeName(account)
    local st
    if result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_ACCEPT then st = "a"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_DECLINE then st = "d"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICATION_PROCESSED_RESCIND then st = "w"
    elseif result == GUILD_PROCESS_APP_RESPONSE_APPLICANT_IN_MAX_GUILDS then self:AppFiveGuilds(guildId, account) end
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

-- Actions ------------------------------------------------------------------------------

-- Where the application is in the game's list now, or nil.
local function IndexOf(guildId, name)
    local wanted = zo_strlower(name)
    for i = 1, GetGuildFinderNumGuildApplications(guildId) do
        local _, _, _, _, account = GetGuildFinderGuildApplicationInfoAt(guildId, i)
        if zo_strlower(U.NormalizeName(account)) == wanted then return i end
    end
end

local function CanManage(guildId) return U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_APPLICATIONS) end

local function GuildFull(guildId)
    local numMembers, _, _, numInvitees = GetGuildInfo(guildId)
    return (numMembers or 0) + (numInvitees or 0) >= MAX_GUILD_MEMBERS
end

-- Accept is one click (Albert). Returns true when the game took it.
function Recruit:AppAccept(guildId, name, quiet)
    if not CanManage(guildId) then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_ACCEPT), U.GuildName(guildId)) return false end
    if GuildFull(guildId) then U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_FULL), U.GuildName(guildId)) return false end
    local index = IndexOf(guildId, name)
    if not index then U.Print(GetString(SI_FURYSGUILDTOOLSET_S_APPLICATION_TO_IS_NO_LONGER), name, U.GuildName(guildId)) self:AppScan(guildId) return false end
    local result = AcceptGuildApplication(guildId, index)
    if ZO_GuildFinder_Manager.IsFailedApplicationResult(result) then
        if result == GUILD_PROCESS_APP_RESPONSE_APPLICANT_IN_MAX_GUILDS then
            self:AppFiveGuilds(guildId, name)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_ACCEPT), name, GetString("SI_GUILDPROCESSAPPLICATIONRESPONSE", result))
        end
        return false
    end
    if not quiet then U.Print(GetString(SI_FURYSGUILDTOOLSET_ACCEPTING_INTO), name, U.GuildName(guildId)) end
    return true
end

-- Decline opens the game's own decline window: your saved decline message (you can change
-- it there) and a box to blacklist them too. Nothing happens until you click Confirm.
function Recruit:AppDecline(guildId, name)
    if not CanManage(guildId) then U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DECLINE), U.GuildName(guildId)) return end
    local index = IndexOf(guildId, name)
    if not index then U.Print(GetString(SI_FURYSGUILDTOOLSET_S_APPLICATION_TO_IS_NO_LONGER), name, U.GuildName(guildId)) self:AppScan(guildId) return end
    ZO_Dialogs_ShowPlatformDialog("GUILD_DECLINE_APPLICATION_KEYBOARD", { guildId = guildId, index = index, name = name },
        { mainTextParams = { name } })
end

-- Accept every pending application in the guild shown, one at a time (the game takes one at
-- a time). Asks once first, because it is many people at once.
function Recruit:AcceptAll()
    local guildId = self:AppGuildForAll()
    if not guildId then U.Print(GetString(SI_FURYSGUILDTOOLSET_PICK_ONE_GUILD_FIRST_THE_GUILD)) return end
    local names = {}
    for _, r in pairs(self.sv.apps) do
        if r.g == guildId and r.st == "p" then names[#names + 1] = r.n end
    end
    if #names == 0 then U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_APPLICATIONS_ARE_WAITING_IN), U.GuildName(guildId)) return end
    table.sort(names)
    A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_PENDING), string.format(GetString(#names == 1 and SI_FURYSGUILDTOOLSET_ACCEPT_INTO_1_APPLICATION or SI_FURYSGUILDTOOLSET_ACCEPT_INTO_N_APPLICATIONS), #names,
        U.GuildName(guildId), table.concat(names, ", ")), function()
        self.acceptQueue = { guildId = guildId, names = names, i = 0, done = 0 }
        self:AcceptNext()
    end)
end

function Recruit:AcceptNext()
    local q = self.acceptQueue
    if not q then return end
    q.i = q.i + 1
    local name = q.names[q.i]
    if not name then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_OF_ACCEPTED_INTO), q.done, #q.names, U.GuildName(q.guildId))
        self.acceptQueue = nil
        return
    end
    if self:AppAccept(q.guildId, name, true) then
        q.done = q.done + 1   -- the game's answer (AppResponse) moves on to the next one
    else
        zo_callLater(function() self:AcceptNext() end, ACCEPT_ALL_GAP_MS)
    end
end

-- The one guild "Accept all" works on: the guild filter, or the only guild with pending ones.
function Recruit:AppGuildForAll()
    local one = GT.Report.OneGuild(self.sv.appGuild)
    if one then return one end
    local found
    for _, r in pairs(self.sv.apps) do
        if r.st == "p" then
            if found and found ~= r.g then return nil end
            found = r.g
        end
    end
    return found
end

-- The game's own Applications page for a guild.
-- (The same calls as the Command Center tile.)
function Recruit:OpenGamePage(guildId)
    guildId = guildId or self:GuildId()
    for index = 1, GetNumGuilds() do
        if GetGuildId(index) == guildId then GUILD_SELECTOR:SelectGuildByIndex(index) end
    end
    GUILD_RECRUITMENT_KEYBOARD:ShowApplicationsList()
    MAIN_MENU_KEYBOARD:ShowSceneGroup("guildsSceneGroup", "guildRecruitmentKeyboard")
end

-- Opens the Toolset window on this view (status bar, chat link, Command Center).
function Recruit:ShowApps()
    if not self.sv.appLog then
        self:OpenGamePage(self:GuildId())
        return
    end
    self:SetView("apps")
    GT.Report:Show("recruit")
end

function Recruit:SetView(view)
    self.view = view
    self.sv.view = view   -- 2026.12.17.01: remembered between logins (List tab standard)
    -- 2026.12.11.08: every view has the search box; Applications searches its own way.
    if self.tabDef then
        if view == "apps" then self.tabDef.searchable = true else self.tabDef.searchable = "rows" end
        -- 2026.12.11.09: several applications can be picked and accepted together.
        self.tabDef.selectable = (view == "apps")
        self.tabDef.GetBulkItems = function(list) return self:AppBulkItems(list) end
    end
    GT.Report:Refresh()
end

-- The view -------------------------------------------------------------------------------

local function Matches(r, show, guildId, search)
    if not GT.Report.GuildShown(guildId, r.g) then return false end   -- 2026.12.11.09: several guilds
    if show ~= "pending" and show ~= "all" and r.st ~= show and not (show == "d" and r.st == "b") then return false end
    if search ~= "" then
        local hay = zo_strlower(table.concat({ r.n or "", r.c or "", r.m or "", r.by or "" }, " "))
        if not hay:find(search, 1, true) then return false end
    end
    return true
end

function Recruit:AppList()
    local sv = self.sv
    local search = zo_strlower(zo_strtrim(self.tabDef and self.tabDef.searchText or ""))
    local list = {}
    for _, r in pairs(sv.apps) do
        if Matches(r, sv.appShow, sv.appGuild, search) then list[#list + 1] = r end
    end
    local pendingFirst = sv.appShow == "pending"
    table.sort(list, function(a, b)
        -- 2026.12.14.06: open whisper invites count as waiting too
        local aw, bw = a.st == "p" or a.st == "i", b.st == "p" or b.st == "i"
        if pendingFirst and aw ~= bw then return aw end
        return (a.at or a.seen) > (b.at or b.seen)
    end)
    return list
end

function Recruit:AppSummary()
    local counts, total = {}, 0
    for _, r in pairs(self.sv.apps) do
        if GT.Report.GuildShown(self.sv.appGuild, r.g) then
            counts[r.st] = (counts[r.st] or 0) + 1
            total = total + 1
        end
    end
    local parts = {}
    for _, st in ipairs({ "i", "a", "d", "b", "w", "x", "j", "n", "c" }) do
        if counts[st] then parts[#parts + 1] = string.format("%d %s", counts[st], U.Lower(STATUS[st].word)) end
    end
    local where = GT.Report.GuildsText(self.sv.appGuild, GetString(SI_FURYSGUILDTOOLSET_ALL_YOUR_GUILDS))
    return string.format(GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_PENDING_IN_THE_LOG_LAST),
        where, counts.p or 0, total, self.sv.appKeepDays, #parts > 0 and (": " .. table.concat(parts, ", ")) or "")
end

local function Fill(columns)
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    return math.max(120, 1140 - used)
end

function Recruit:AppColumns()
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 130 },
        { title = GetString(SI_LIBFURY_W_ACCOUNT), width = 170, tip = GetString(SI_FURYSGUILDTOOLSET_THE_ACCOUNT_THAT_APPLIED) },
        { title = GetString(SI_FURYSGUILDTOOLSET_CHARACTER), width = 160, tip = GetString(SI_FURYSGUILDTOOLSET_THE_CHARACTER_THEY_APPLIED_WITH) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 80, tip = GetString(SI_FURYSGUILDTOOLSET_CHAMPION_POINTS_OR_LEVEL_BELOW_50) },
        { title = GetString(SI_FURYSGUILDTOOLSET_APPLIED), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_WHEN_THEY_APPLIED_THE_GAME_GIVES) },
        { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), width = 150, tip = GetString(SI_FURYSGUILDTOOLSET_PENDING_WITH_TIME_LEFT_ACCEPTED_DECLINED) },
        { title = GetString(SI_FURYSGUILDTOOLSET_BY), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_WHO_ACCEPTED_DECLINED_OR_BLACKLISTED_THEM) },
    }
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_APPLICATION_2), width = Fill(columns), tip = GetString(SI_FURYSGUILDTOOLSET_WHAT_THEY_WROTE_FOR_A_WHISPER) }
    return columns
end

function Recruit:AppTip(r)
    if r.src == "w" or r.src == "i" then
        local lines = { r.n, string.format(GetString(r.src == "w" and SI_FURYSGUILDTOOLSET_WHISPERED_A_KEYWORD_YOU_INVITED_THEM_TIME or SI_FURYSGUILDTOOLSET_YOU_INVITED_THEM_TIME), When(r.seen)) }
        if r.st ~= "i" then lines[#lines + 1] = StatusText(r, true) .. (r.done and (", " .. When(r.done)) or "") end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "\"" .. (r.m or "") .. "\""
        return table.concat(lines, "\n")
    end
    local lines = { string.format("%s, %s, %s", r.n, r.c or "?", LevelText(r)) }
    if r.cl and r.cl ~= 0 then lines[#lines + 1] = zo_strformat("<<1>>, <<2>>", GetClassName(GENDER_MALE, r.cl), GetAllianceName(r.al)) end
    if r.ap then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ACHIEVEMENT_POINTS), LibFury.Num(r.ap)) end
    lines[#lines + 1] = (r.times or 1) > 1 and string.format(GetString(SI_FURYSGUILDTOOLSET_APPLIED_TIME_APPLIED_N_TIMES), When(r.at or r.seen), r.times)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_APPLIED_TIME), When(r.at or r.seen))
    if r.st == "p" then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_EXPIRES_IN_TIME), U.FormatDuration((r.exp or 0) - GetTimeStamp()))
    else
        lines[#lines + 1] = (r.by and string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_BY_NAME), StatusText(r, true), r.by) or StatusText(r, true)) .. (r.done and (", " .. When(r.done)) or "")
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = (r.m and r.m ~= "") and ("\"" .. r.m .. "\"") or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE)
    return table.concat(lines, "\n")
end

function Recruit:AppRows()
    self:AppScanAll()
    local rows = {}
    for _, r in ipairs(self:AppList()) do
        local text = (r.m and r.m ~= "") and Recruit.Short(r.m, 90) or (r.src == "i" and (r.by == GetDisplayName() and (GetString(SI_FURYSGUILDTOOLSET_YOU_INVITED_THEM_2)) or GetString(SI_FURYSGUILDTOOLSET_INVITED_2)) or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE_2))
        -- 2026.12.20.04: a former member (gold, returning player icon; tooltip has their old rank).
        local members = GT:GetModule("members")
        local row = { cells = { U.GuildName(r.g), members:FormerName(r.g, r.n), r.c or "", LevelText(r), When(r.at or r.seen), StatusText(r), r.by or "", text },
            sortKeys = { [4] = (r.cp or 0) + (r.lv or 0), [5] = -(r.at or r.seen) },
            faded = r.st ~= "p" and r.st ~= "i",
            key = r.n .. "|" .. r.g, sel = { name = r.n, guildId = r.g },   -- 2026.12.11.09: Ctrl-click / Shift-click
            tooltip = self:AppTip(r) }
        local former = members:ReturningLine(r.g, r.n)
        if former then row.tooltip = row.tooltip .. "\n\n" .. former end
        rows[#rows + 1] = GT.Report.AddMenu(row, self:AppMenu(r))
    end
    return rows
end

-- 2026.12.11.09: what the "N selected" button offers for applications. list = { { name =,
-- guildId = }, ... }. Accept asks once with the names, then accepts them one at a time.
-- Declining stays one by one, because the game asks for a message and a blacklist tick each time.
function Recruit:AppBulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    local pending = {}
    for _, entry in ipairs(list) do
        local r
        for _, other in pairs(self.sv.apps) do
            if other.g == entry.guildId and other.n == entry.name then r = other break end
        end
        if r and r.st == "p" then pending[#pending + 1] = entry end
    end
    -- 2026.12.14.05: one welcome naming every picked application (one guild at a time: one chat box).
    local guildId, names = list[1] and list[1].guildId, {}
    for _, entry in ipairs(list) do
        if entry.guildId ~= guildId then names = nil break end
        if WelcomeOK(self:AppRecord(entry.guildId, entry.name)) then names[#names + 1] = entry.name end
    end
    if names and #names > 0 and self:HasWelcome(guildId) then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_TO_IN_GUILD_CHAT), #names),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_ONE_WELCOME_NAMING_THEM_ALL_IN), U.GuildName(guildId)),
            fn = function() self:AppWelcome(guildId, names) end }
    end
    if #pending > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_PENDING_ASKS_FIRST), #pending), fn = function()
            A.Confirm(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_APPLICATIONS), string.format(GetString(#pending == 1 and SI_FURYSGUILDTOOLSET_ACCEPT_THEY_ARE_ACCEPTED_ONE_AT_1_APPLICATION or SI_FURYSGUILDTOOLSET_ACCEPT_THEY_ARE_ACCEPTED_ONE_AT_N_APPLICATIONS), #pending,
                GT.Report.NameList(pending)), function()
                GT.Report:RunBulk(self.tabDef, GetString(SI_FURYSGUILDTOOLSET_ACCEPT_APPLICATIONS), pending, function(entry)
                    return self:AppAccept(entry.guildId, entry.name, true)
                end)
            end)
        end }
    end
    return items
end

function Recruit:HasWelcome(guildId)
    local welcome = self:WelcomeFor(guildId)
    return welcome and zo_strtrim(welcome.text or "") ~= ""
end

function Recruit:AppRecord(guildId, name)
    for _, r in pairs(self.sv.apps) do
        if r.g == guildId and r.n == name then return r end
    end
end

-- The picked rows in r's guild, when r is one of them; otherwise just r. Read at click time.
function Recruit:AppPicked(r)
    local tab = self.tabDef
    if not (tab and tab.selection and tab.selInfo and tab.selection:Has(r.n .. "|" .. r.g)) then return { r.n } end
    local names = {}
    for _, key in ipairs(tab.selection:List()) do
        local entry = tab.selInfo[key]
        if type(entry) == "table" and entry.guildId == r.g and WelcomeOK(self:AppRecord(entry.guildId, entry.name)) then
            names[#names + 1] = entry.name
        end
    end
    return #names > 0 and names or { r.n }
end

-- One welcome in the guild chat box naming everyone (Recruit:WelcomeInChat adds each name to
-- the waiting welcome; past the chat limit the rest get a [Say welcome] link). Never sends.
function Recruit:AppWelcome(guildId, names)
    for _, name in ipairs(names) do self:WelcomeInChat(guildId, name, true) end
end

function Recruit:AppMenu(r)
    local g, name = r.g, r.n
    local items = {}
    if r.st == "p" then
        if CanManage(g) then
            items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ACCEPT_NAME), name), tip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTS_THE_APPLICATION_RIGHT_AWAY_ONE),
                fn = function() self:AppAccept(g, name) end }
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DECLINE_ASKS_FIRST), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_DECLINE_WINDOW),
                fn = function() self:AppDecline(g, name) end }
        else
            items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ACCEPT_OR_DECLINE_YOUR_RANK_CAN), tip = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_THIS_GUILD_DOESN),
                fn = function() U.Print(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE), U.GuildName(g)) end }
        end
    end
    -- 2026.12.17.05 (Albert, G8): take back an invite they haven't answered yet, like the game
    -- roster's "Uninvite from Guild". Needs the Remove permission, as in the game.
    if r.st == "i" and U.HasPermission(g, GUILD_PERMISSION_REMOVE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE_ASKS_FIRST), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_BACK_THE_INVITE_TO_GUILD), U.GuildName(g)),
            fn = function() self:AppUninvite(g, name) end }
    end
    items[#items + 1] = { label = r.src == "w" and (GetString(SI_FURYSGUILDTOOLSET_SHOW_WHAT_THEY_WHISPERED)) or GetString(SI_FURYSGUILDTOOLSET_SHOW_THE_WHOLE_APPLICATION), tip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_WHAT_THEY_WROTE_IN_A),
        fn = function() GT.Report:ShowCopy((r.m and r.m ~= "") and r.m or GetString(SI_FURYSGUILDTOOLSET_NO_MESSAGE)) end }
    -- 2026.12.14.03 (Albert): the join welcome from here too, for a missed Enter. Same as the
    -- Members tab item: only fills the chat box, never sends. Not for declined, withdrawn or expired.
    -- 2026.12.14.05: with several rows picked (Ctrl-click / Shift-click), one welcome names them all.
    if WelcomeOK(r) and self:HasWelcome(g) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN), name, U.GuildName(g)),
            fn = function() self:AppWelcome(g, self:AppPicked(r)) end }
    end
    for _, item in ipairs(GT.Report.ContactItems(name, { guildId = g })) do items[#items + 1] = item end
    if r.st ~= "p" then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_THE_LOG), tip = GetString(SI_FURYSGUILDTOOLSET_FORGETS_THIS_APPLICATION_NOTHING_CHANGES_IN),
            fn = function() self.sv.apps[Key(g, name)] = nil; GT.Report:RefreshIfShown() end }
    end
    return items
end

function Recruit:AppUninvite(guildId, name)
    local function StillInvited()
        local wanted = zo_strlower(name)
        for i = 1, GetNumGuildInvitees(guildId) do
            if zo_strlower(U.NormalizeName(GetGuildInviteeInfo(guildId, i))) == wanted then return true end
        end
        return false
    end
    if not StillInvited() then U.Print(GetString(SI_FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_THEY), name, U.GuildName(guildId)) return end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE), string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_BACK_THE_INVITE_TO_FOR), U.GuildName(guildId), name), GetString(SI_FURYSGUILDTOOLSET_TAKE_BACK), function()
        if not StillInvited() then U.Print(GetString(SI_FURYSGUILDTOOLSET_HAS_NO_OPEN_INVITE_TO_ANYMORE), name, U.GuildName(guildId)) return end
        GuildUninvite(guildId, name)
        local r = self.sv.apps[Key(guildId, U.NormalizeName(name))]
        if r and r.st == "i" then r.st, r.done = "c", GetTimeStamp() end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_FOR_TAKEN_BACK), U.GuildName(guildId), name)
        self:AppChanged()
    end)
end

-- Guilds that have something in the log, in your guild order.
function Recruit:AppGuilds()
    local has = {}
    for _, r in pairs(self.sv.apps) do has[r.g] = true end
    local list = {}
    for _, guildId in ipairs(U.GetGuildIds()) do if has[guildId] then list[#list + 1] = guildId end end
    return list
end

-- 2026.12.11.08 (Albert: drop-downs, not clicking through): Show and Guild are drop-downs.
-- Show keeps Pending first and All on top; the single statuses follow A to Z.
local SHOW_MENU = {}
for i, s in ipairs(SHOW) do SHOW_MENU[i] = s end
do
    local top = { table.remove(SHOW_MENU, 1), table.remove(SHOW_MENU, 1) }
    table.sort(SHOW_MENU, function(a, b) return a.label < b.label end)
    table.insert(SHOW_MENU, 1, top[2])
    table.insert(SHOW_MENU, 1, top[1])
end

function Recruit:AppFooter()
    local sv = self.sv
    local footer = {
        self:ViewButton(),
        GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_MENU, sv.appShow,
            GetString(SI_FURYSGUILDTOOLSET_PENDING_FIRST_ALL_NEWEST_FIRST_OR), function(id) sv.appShow = id end),
    }
    local guilds = self:AppGuilds()
    if #guilds > 1 or GT.Report.GuildsText(sv.appGuild, "") ~= "" then
        local choices = { { id = 0, label = GetString(SI_FURYSGUILDTOOLSET_ALL_GUILDS) } }
        for _, c in ipairs(GT.Report.GuildChoices()) do
            for _, guildId in ipairs(guilds) do
                if c.id == guildId then choices[#choices + 1] = c end
            end
        end
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), choices, sv.appGuild,
            GetString(SI_FURYSGUILDTOOLSET_WHICH_GUILDS_APPLICATIONS_TO_SHOW_GUILDS), function(value) sv.appGuild = value end, true)
    end
    footer[#footer + 1] = self:InviteButton(GT.Report.OneGuild(sv.appGuild))
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ACCEPT_ALL_PENDING), tip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTS_EVERY_PENDING_APPLICATION_IN_THE),
        fn = function() self:AcceptAll() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_OPEN_GAME_PAGE), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_OWN_GUILD),
        fn = function() self:OpenGamePage(GT.Report.OneGuild(sv.appGuild) or self:GuildId()) end }
    return footer
end

function Recruit:AppExportLines()
    local lines = { table.concat({ "Guild", "Account", "Character", "Level", "Applied", "Status", "By", "Closed", "Application" }, "\t") }
    for _, r in ipairs(self:AppList()) do
        lines[#lines + 1] = table.concat({ U.GuildName(r.g), r.n, r.c or "", LevelText(r), U.FormatDate(r.at or r.seen),
            StatusText(r, true), r.by or "", r.done and U.FormatDate(r.done) or "", ((r.m or ""):gsub("[\t\r\n]+", " ")) }, "\t")
    end
    return lines
end

-- Status bar: "Applications N" is its own label, so a click on it opens this view and a drag
-- anywhere else still moves the bar.
function Recruit:AppBarClick(button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    self:ShowApps()
end

function Recruit:AppBarTip()
    if self.sv.appLog then return GetString(SI_FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN) end
    return GetString(SI_FURYSGUILDTOOLSET_PENDING_GUILD_APPLICATIONS_CLICK_TO_OPEN_2)
end

-- Settings: one box on the Recruiting page.
function Recruit:AppSettings(controls)
    local sv, dflt = self.sv, self.defaults
    controls[#controls + 1] = { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_APPLICATIONS_LOG) }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_A_LOG_OF_GUILD_APPLICATIONS), requiresReload = true,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_SAVES_EVERY_APPLICATION_TO_YOUR_GUILDS),
        getFunc = function() return sv.appLog end, setFunc = function(v) sv.appLog = v; self:ListenApps(); GT.Report:RefreshIfShown() end, default = dflt.appLog }
    controls[#controls + 1] = { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_CLOSED_APPLICATIONS_FOR_DAYS), min = 7, max = 365, step = 1,
        tooltip = GetString(SI_FURYSGUILDTOOLSET_ACCEPTED_DECLINED_WITHDRAWN_AND_EXPIRED_APPLICAT),
        getFunc = LibFury.SvGet(sv, "appKeepDays"), setFunc = LibFury.SvSet(sv, "appKeepDays"), default = dflt.appKeepDays,
        disabled = function() return not sv.appLog end }
    controls[#controls + 1] = { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_CHAT_LINE_FOR_NEW_APPLICATIONS),
        tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WITH_A_SEE),
        getFunc = LibFury.SvGet(sv, "appChat"), setFunc = LibFury.SvSet(sv, "appChat"), default = dflt.appChat,
        disabled = function() return not sv.appLog end }
end
