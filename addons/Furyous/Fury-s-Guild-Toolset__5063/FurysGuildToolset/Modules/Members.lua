-- Members: a roster overview (rank, time in guild, time at rank, last online, guild note)
-- and an Inactive tab that flags members who have been offline too long.
-- API limits:
--   * The roster only gives "seconds since logoff" (GetGuildMemberInfo). That is when the
--     member last logged off, so "last online" is a date, not an exact login time.

local GT = FurysGuildToolset
local U = GT.Util

local Members = GT:RegisterModule("members", {})
Members.inner = {}   -- what the Members files share
local I = Members.inner

-- Own LibHistoire reader (see Core/History.lua) that reads all the roster history LibHistoire
-- has saved, not just the look-back period, so join and rank dates go back as far as possible.
-- Only the latest join, rank change and promotion of current members are kept (rankInfo).
Members.historyReader = "members"
Members.historyReadAll = true

local DAY = 86400
local RULE_OFFICER, RULE_MEMBER, RULE_RECRUIT, RULE_OFF = "officer", "member", "recruit", "off"
local RULE_LABELS = { [RULE_OFFICER] = GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT),
    [RULE_MEMBER] = GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT), [RULE_RECRUIT] = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT),
    [RULE_OFF] = GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED) }
local RULE_BY_LABEL = { [GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT)] = RULE_OFFICER,
    [GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT)] = RULE_MEMBER, [GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT)] = RULE_RECRUIT,
    [GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED)] = RULE_OFF }

Members.defaults = {
    inactiveEnabled = false,   -- every feature starts turned off on a new install
    officerDays = 30,
    memberDays = 21,
    recruitDays = 14,
    alertOnLogin = false,
    alertOnScreen = true,    -- off = the login notice only goes to chat
    -- Contact templates. <<1>> = @name, <<2>> = guild, <<3>> = days offline, <<4>> = their limit in days.
    contactSubject = "<<2>>",
    contactText = GetString(SI_FURYSGUILDTOOLSET_HI),
    inactiveSubject = GetString(SI_FURYSGUILDTOOLSET_WE_MISS_YOU_IN),
    inactiveText = GetString(SI_FURYSGUILDTOOLSET_HI_YOU_HAVEN_T_LOGGED_IN),
    removeNote = GetString(SI_FURYSGUILDTOOLSET_REMOVED_FROM_THE_ROSTER),
    -- Mails sent after a confirmed kick from the Inactive tab, or a blacklist (off until turned on).
    -- Kick: <<1>> = @name, <<2>> = guild, <<3>> = days offline, <<4>> = their limit in days.
    -- Blacklist: <<1>> = @name, <<2>> = guild, <<3>> = the reason (the blacklist note).
    kickMail = false,
    kickSubject = GetString(SI_FURYSGUILDTOOLSET_REMOVED_FROM_FOR_INACTIVITY),
    kickText = GetString(SI_FURYSGUILDTOOLSET_HI_YOU_WERE_REMOVED_FROM_BECAUSE),
    blacklistMail = false,
    blacklistSubject = GetString(SI_FURYSGUILDTOOLSET_GUILD_BLACKLIST),
    blacklistText = GetString(SI_FURYSGUILDTOOLSET_HI_YOU_HAVE_BEEN_ADDED_TO),
    rankRules = {},   -- [guildId] = { [rankIndex] = "officer" | "member" | "recruit" | "off" }; missing = default
    dismissed = {},   -- ["guildId:@name"] = when they had last logged off at the time you dismissed them
    rankInfo = {},    -- [guildId] = { ["@name"] = { joined, changed, promoted } }
    oldest = {},      -- [guildId] = oldest roster event timestamp we have seen
    -- Old ranks of people who left or were kicked (Modules/RemovedMembers.lua).
    lastRank = {},    -- [guildId] = { ["@name"] = rankId } every current member, saved at login and kept current
    lastRankAt = {},  -- [guildId] = when lastRank was last read from the whole roster
    removed = {},     -- [guildId] = { ["@name"] = { rankId, rank, left, by, histLeft, after } }
    returnAlert = false,   -- chat line when someone with an old rank comes back
    filter = { guildId = 0, sort = "name", groupRank = true, rank = "", hideOffline = false },                -- Members tab
    inactiveFilter = { sort = "offline", desc = true, groupRank = true, rank = "" },  -- Inactive tab
}

-- Settings each guild has its own copy of (see GT:GuildSettings). Per-rank rules are kept per guild in rankRules.
Members.guildKeys = { "inactiveEnabled", "officerDays", "memberDays", "recruitDays", "contactSubject", "contactText",
    "inactiveSubject", "inactiveText", "removeNote", "kickMail", "kickSubject", "kickText", "blacklistMail",
    "blacklistSubject", "blacklistText" }

function Members:G(guildId)
    return GT:GuildSettings(self, guildId)
end

function Members:Initialize(sv)
    self.sv = sv
    -- Rank dates logged by the History tab before this module existed. Once the History log has been
    -- read (it is read in pieces after the load).
    local log = GT:GetModule("log")
    log:WhenReady(function()
        for _, e in ipairs(log.entries) do
            if e.t == "join" then self:Apply(e.g, "join", e.who, e.ts, e.rank)
            elseif e.t == "app_ok" then self:Apply(e.g, "join", e.target, e.ts, e.rank)
            elseif e.t == "promote" or e.t == "demote" then self:Apply(e.g, e.t, e.target, e.ts, e.rank)
            elseif e.t == "leave" then self:Apply(e.g, "leave", e.who, e.ts)
            elseif e.t == "kick" then self:Apply(e.g, "leave", e.target, e.ts, nil, nil, e.who)
            end
        end
    end)
    -- The Last promoted column is gone (Time at rank shows the same); its sort falls back.
    if self.sv.filter.sort == "promoted" then self.sv.filter.sort = "atrank" end
    self:RegisterTabs()
    self:RegisterRemovedEvents()
    -- Kicking (or Set rank) only asks the server; the roster changes a moment later.
    -- Redraw when it does, so kicked members drop off Members and Inactive right away
    -- and the counts and open slots stay right. Joins and leaves by anyone else count too.
    local function RosterChanged() GT.Report:RefreshIfShown() end
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_MEMBER_REMOVED, RosterChanged)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_MEMBER_ADDED, RosterChanged)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_MEMBER_RANK_CHANGED, RosterChanged)
    -- Pending invites show at the bottom of the list, like the game roster.
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_INVITE_PLAYER_SUCCESSFUL, RosterChanged)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_INVITE_REMOVED, RosterChanged)
end

function Members:GetHistoryCategories()
    return { GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

function Members:OnHistoryEvent(guildId, category, info, isLive)
    local t = info.eventType
    -- The rank in each event too, for the old rank of people who leave.
    local rankName, rankId = info.rankName, info.rankId
    -- a rank deleted since
    if rankName == GetString(SI_GUILD_HISTORY_DEFAULT_PARSED_TEXT) then
        rankName = nil
    end
    if t == GUILD_HISTORY_ROSTER_EVENT_JOIN then
        self:Apply(guildId, "join", info.actingDisplayName, info.timestampS, rankName, rankId)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_APPLICATION_ACCEPTED then
        self:Apply(guildId, "join", info.targetDisplayName, info.timestampS, rankName, rankId)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_PROMOTE then
        self:Apply(guildId, "promote", info.targetDisplayName, info.timestampS, rankName, rankId)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_DEMOTE then
        self:Apply(guildId, "demote", info.targetDisplayName, info.timestampS, rankName, rankId)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_LEAVE then
        self:Apply(guildId, "leave", info.actingDisplayName, info.timestampS)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_KICKED then
        self:Apply(guildId, "leave", info.targetDisplayName, info.timestampS, nil, nil, info.actingDisplayName)
    else
        return
    end
    -- While the backlog is read (thousands of events the first time), redraw once at the end instead.
    if isLive then GT.Report:RefreshIfShown() end
end

function Members:OnHistoryCaughtUp()
    GT.Report:RefreshIfShown()
end

-- Events can arrive out of order (backlog, filled gaps), so keep the newest time of each kind.
-- rankName/rankId: the rank in a join, promotion or demotion. kickedBy: who kicked them (leave).
function Members:Apply(guildId, kind, name, ts, rankName, rankId, kickedBy)
    if not name or name == "" or not ts then return end
    if not self.sv.oldest[guildId] or ts < self.sv.oldest[guildId] then self.sv.oldest[guildId] = ts end
    self.sv.rankInfo[guildId] = self.sv.rankInfo[guildId] or {}
    local members = self.sv.rankInfo[guildId]
    local rec = members[name]
    if kind == "leave" then
        if not rec or ts >= (rec.changed or 0) then
            -- Keep the rank they had when they left (Modules/RemovedMembers.lua).
            self:RememberFromHistory(guildId, name, ts, kickedBy, rec and rec.rank, rec and rec.rankId)
        end
        if rec and ts >= (rec.changed or 0) then members[name] = nil end
        return
    end
    rec = rec or {}
    members[name] = rec
    if kind == "join" and ts > (rec.joined or 0) then rec.joined = ts end
    if kind == "join" then self:NoteRejoin(guildId, name, ts) end   -- back after leaving
    if (rankName or rankId) and ts >= (rec.rankTs or 0) then
        rec.rank = (rankName and rankName ~= "") and rankName or nil
        rec.rankId = (rankId and rankId > 0) and rankId or nil
        rec.rankTs = ts
    end
    if ts > (rec.changed or 0) then rec.changed = ts end
    if kind == "promote" and ts > (rec.promoted or 0) then rec.promoted = ts end
end

function Members:OnPlayerActivated()
    -- Forget people who are no longer in the guild, so the saved data stays small.
    for guildId, members in pairs(self.sv.rankInfo) do
        local inGuild = U.IsPlayerInGuild(guildId)
        if not inGuild then self.sv.rankInfo[guildId] = nil end
        for name in pairs(inGuild and members or {}) do
            if not U.IsMember(guildId, name) then members[name] = nil end
        end
    end
    -- Who left or came back while you were away (Modules/RemovedMembers.lua).
    self:CheckRemovedAtLogin()
    -- The roster is loaded by now; give it a moment and report who is inactive.
    if self.sv.alertOnLogin then
        zo_callLater(function()
            local n = #self:GetInactive()
            if n > 0 then
                local text = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_BEEN_OFFLINE_LONGER_THAN_YOUR_LIMIT), n)
                -- "On screen" off keeps it in chat only
                if self.sv.alertOnScreen == false then
                    GT.Theme.Chat(text, nil, "alert")
                else
                    U.Alert(text)
                end
            end
        end, 5000)
    end
end

-- Roster

-- Every member of a guild: { guildId, name, note, rankIndex, rankName, online, lastOnline, offlineSecs
-- } Read once per redraw of the window (the Members and Inactive tab buttons, the top line and the
-- rows all share it) instead of once for each of them.
function Members:GetRoster(guildId)
    return GT.Report:Cached("members:roster:" .. guildId, function() return self:ReadRoster(guildId) end)
end

-- One member's row, from what GetGuildMemberInfo(guildId, i) answered.
local function RosterRow(guildId, i, now, name, note, rankIndex, status, secsSinceLogoff)
    local online = status ~= PLAYER_STATUS_OFFLINE
    -- The character they are on now, or were on last (the game keeps it for offline members).
    local _, character, zoneName, classId, alliance, level, championPoints = GetGuildMemberCharacterInfo(guildId, i)
    return {
        status = status, character = zo_strformat("<<1>>", character), zone = zo_strformat("<<1>>", zoneName),
        classId = classId, alliance = alliance, level = level, championPoints = championPoints,
        guildId = guildId, name = name, note = note, rankIndex = rankIndex,
        rankName = GetFinalGuildRankName(guildId, rankIndex),
        online = online, offlineSecs = online and 0 or secsSinceLogoff,
        lastOnline = online and now or (now - secsSinceLogoff),
    }
end

function Members:ReadRoster(guildId)
    local list, now = {}, GetTimeStamp()
    for i = 1, GetNumGuildMembers(guildId) do
        list[#list + 1] = RosterRow(guildId, i, now, GetGuildMemberInfo(guildId, i))
    end
    return list
end

function Members:GetRankInfo(guildId, name)
    local members = self.sv.rankInfo[guildId]
    return members and members[name]
end

local function FormatDay(ts)
    return os.date("%Y-%m-%d", ts)
end

-- "12.3d (since 2026-11-05)" or "before 2026-10-19" when we have no rank change for them.
function Members:DescribeRankTime(member)
    local rec = self:GetRankInfo(member.guildId, member.name)
    if rec and rec.changed then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_SINCE_DAY), U.FormatDuration(GetTimeStamp() - rec.changed),
                FormatDay(rec.changed)),
            rec.changed
    end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_BEFORE_DAY), FormatDay(oldest))
        or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

-- "120.4d (since 2026-07-28)" or "since before 2026-10-19" when we never saw them join.
function Members:DescribeJoined(member)
    local rec = self:GetRankInfo(member.guildId, member.name)
    if rec and rec.joined then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_SINCE_DAY), U.FormatDuration(GetTimeStamp() - rec.joined),
                FormatDay(rec.joined)),
            rec.joined
    end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_BEFORE_DAY), FormatDay(oldest))
        or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

function Members:DescribePromoted(member)
    local rec = self:GetRankInfo(member.guildId, member.name)
    if rec and rec.promoted then return FormatDay(rec.promoted), rec.promoted end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_NONE_SINCE_DAY), FormatDay(oldest))
        or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

function Members:DescribeOnline(member)
    if member.online then return GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_DAY_DURATION_AGO), FormatDay(member.lastOnline),
        U.FormatDuration(member.offlineSecs))
end

-- Settings

function Members:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ALERT_AT_LOGIN),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_TELL_ME_AT_LOGIN_HOW_MANY),
          getFunc = LibFury.SvGet(sv, "alertOnLogin"), setFunc = LibFury.SvSet(sv, "alertOnLogin"), default = defaults.alertOnLogin },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN_TIP),
          getFunc = function() return sv.alertOnScreen ~= false end, setFunc = function(value) sv.alertOnScreen = value end,
          disabled = function() return not sv.alertOnLogin end, default = defaults.alertOnScreen },
        -- Old ranks of people who left; Members tab Show: Removed lists them.
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TELL_ME_WHEN_A_REMOVED_MEMBER_COMES_BACK),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WHEN_SOMEONE_WHO_LEFT),
          getFunc = LibFury.SvGet(sv, "returnAlert"), setFunc = LibFury.SvSet(sv, "returnAlert"), default = defaults.returnAlert },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_LIMITS_THE_LIMIT_FOR_EACH) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_5)),
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY),
        state = function() return self:AnyInactiveOn() end, controls = controls }
end

-- One guild's inactivity settings and rank rules, inside that guild's Rules submenu.
function Members:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local function Refresh() GT.Report:RefreshIfShown() end
    local list = {
        { type = "header", name = "Inactive members" },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS),
          getFunc = function() return g.inactiveEnabled end,
          setFunc = function(v) g.inactiveEnabled = v; Refresh() end, default = defaults.inactiveEnabled },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.officerDays end, setFunc = function(v) g.officerDays = v; Refresh() end,
              default = defaults.officerDays,
          disabled = function() return not g.inactiveEnabled end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.memberDays end, setFunc = function(v) g.memberDays = v; Refresh() end,
              default = defaults.memberDays,
          disabled = function() return not g.inactiveEnabled end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.recruitDays end, setFunc = function(v) g.recruitDays = v; Refresh() end,
              default = defaults.recruitDays,
          disabled = function() return not g.inactiveEnabled end },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_FOR_EACH_RANK_CHOOSE_WHICH_LIMIT) },
    }
    local choices = { RULE_LABELS[RULE_OFFICER], RULE_LABELS[RULE_MEMBER], RULE_LABELS[RULE_RECRUIT], RULE_LABELS[RULE_OFF] }
    for rankIndex = 1, GetNumGuildRanks(guildId) do
        local r = rankIndex
        list[#list + 1] = {
            type = "dropdown", name = string.format("%d %s", r, GetFinalGuildRankName(guildId, r)), choices = choices,
            getFunc = function() return RULE_LABELS[self:GetRule(guildId, r)] end,
            setFunc = function(v) self:SetRule(guildId, r, RULE_BY_LABEL[v]); Refresh() end,
            default = RULE_LABELS[self:GetDefaultRule(guildId, r)],
            disabled = function() return not g.inactiveEnabled end,
        }
    end
    local texts = {
        { type = "header", name = "Contact texts" },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NAME_GUILD_DAYS_OFFLINE_THEIR_LIMIT) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_TAB_SUBJECT), getFunc = LibFury.SvGet(g, "contactSubject"),
          setFunc = LibFury.SvSet(g, "contactSubject"), default = defaults.contactSubject },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_TAB_MESSAGE), isMultiline = true,
            getFunc = LibFury.SvGet(g, "contactText"),
          setFunc = LibFury.SvSet(g, "contactText"), default = defaults.contactText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_TAB_SUBJECT), getFunc = LibFury.SvGet(g, "inactiveSubject"),
          setFunc = LibFury.SvSet(g, "inactiveSubject"), default = defaults.inactiveSubject },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_TAB_MESSAGE), isMultiline = true,
            getFunc = LibFury.SvGet(g, "inactiveText"),
          setFunc = LibFury.SvSet(g, "inactiveText"), default = defaults.inactiveText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_REASON_KICK_AND_BLACKLIST),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_FILLED_INTO_THE_REASON_BOX_WHEN),
          getFunc = LibFury.SvGet(g, "removeNote"), setFunc = LibFury.SvSet(g, "removeNote"), default = defaults.removeNote },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_WHEN_YOU_KICK_OR_BLACKLIST) },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SENT_IN_THE_BACKGROUND_AFTER_YOU) },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_MAIL_MEMBERS_KICKED_FOR_INACTIVITY),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_KICK_ON_THE_INACTIVE_TAB_MAILS),
          getFunc = LibFury.SvGet(g, "kickMail"), setFunc = LibFury.SvSet(g, "kickMail"), default = defaults.kickMail },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NAME_GUILD_DAYS_OFFLINE_THEIR_LIMIT_2) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_KICK_SUBJECT), getFunc = LibFury.SvGet(g, "kickSubject"),
          setFunc = LibFury.SvSet(g, "kickSubject"), default = defaults.kickSubject, disabled = function() return not g.kickMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_KICK_MESSAGE), isMultiline = true,
            getFunc = LibFury.SvGet(g, "kickText"),
          setFunc = LibFury.SvSet(g, "kickText"), default = defaults.kickText, disabled = function() return not g.kickMail end },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_MAIL_MEMBERS_YOU_BLACKLIST),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_OR_BLACKLIST_MAILS),
          getFunc = LibFury.SvGet(g, "blacklistMail"), setFunc = LibFury.SvSet(g, "blacklistMail"), default = defaults.blacklistMail },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NAME_GUILD_THE_REASON) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_SUBJECT), getFunc = LibFury.SvGet(g, "blacklistSubject"),
          setFunc = LibFury.SvSet(g, "blacklistSubject"), default = defaults.blacklistSubject,
              disabled = function() return not g.blacklistMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_MESSAGE), isMultiline = true,
            getFunc = LibFury.SvGet(g, "blacklistText"),
          setFunc = LibFury.SvSet(g, "blacklistText"), default = defaults.blacklistText,
              disabled = function() return not g.blacklistMail end },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
    for _, control in ipairs(texts) do controls[#controls + 1] = control end
end

I.DAY, I.RULE_OFFICER, I.RULE_MEMBER, I.RULE_RECRUIT, I.RULE_OFF = DAY, RULE_OFFICER, RULE_MEMBER, RULE_RECRUIT, RULE_OFF
I.RosterRow, I.FormatDay = RosterRow, FormatDay
