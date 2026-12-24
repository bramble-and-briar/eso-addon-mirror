-- Members: a roster overview (rank, time in guild, time at rank, last online, guild note)
-- and an Inactive tab that flags members who have been offline too long.
--
-- API limits:
--   * The roster only gives "seconds since logoff" (GetGuildMemberInfo). That is when the
--     member last logged off, so "last online" is a date, not an exact login time.
--   * The game does not store when someone got their rank. We take it from roster history
--     (promotions, demotions and joins, through LibHistoire, all of it that LibHistoire has
--     saved, see Members.historyReadAll) and from what the History tab has
--     already logged. For anyone whose last rank change is older than that, the tab shows
--     "before <date>", the oldest roster event we have for that guild.
--   * The game does not store when someone joined either. Time in guild comes from the same
--     roster history (their latest join or accepted application), with the same "before <date>"
--     for anyone who joined before the oldest roster event we have.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local Members = GT:RegisterModule("members", {})
-- Own LibHistoire reader (see Core/History.lua) that reads all the roster history LibHistoire
-- has saved, not just the look-back period, so join and rank dates go back as far as possible.
-- Only the latest join, rank change and promotion of current members are kept (rankInfo).
Members.historyReader = "members"
Members.historyReadAll = true

local DAY = 86400
local RULE_OFFICER, RULE_MEMBER, RULE_RECRUIT, RULE_OFF = "officer", "member", "recruit", "off"
local RULE_LABELS = { [RULE_OFFICER] = GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT), [RULE_MEMBER] = GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT), [RULE_RECRUIT] = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT), [RULE_OFF] = GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED) }
local RULE_BY_LABEL = { [GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT)] = RULE_OFFICER, [GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT)] = RULE_MEMBER, [GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT)] = RULE_RECRUIT, [GetString(SI_FURYSGUILDTOOLSET_NOT_CHECKED)] = RULE_OFF }
-- Rank colors by rank number (1 = Guild Master). Ranks past the list reuse the last color.
-- 1.34.51 (Albert: "I want the missing columns from the base game roster on my member list"):
-- status, alliance, rank icon, location, class and level, with the game's own icons.
local STATUS_SHOWN = {
    [PLAYER_STATUS_ONLINE] = { icon = "EsoUI/Art/Contacts/social_status_online.dds", name = GetString(SI_PLAYERSTATUS1), order = 1 },
    [PLAYER_STATUS_AWAY] = { icon = "EsoUI/Art/Contacts/social_status_afk.dds", name = GetString(SI_PLAYERSTATUS2), order = 2 },
    [PLAYER_STATUS_DO_NOT_DISTURB] = { icon = "EsoUI/Art/Contacts/social_status_dnd.dds", name = GetString(SI_FURYSGUILDTOOLSET_DO_NOT_DISTURB), order = 3 },
    [PLAYER_STATUS_OFFLINE] = { icon = "EsoUI/Art/Contacts/social_status_offline.dds", name = GetString(SI_PLAYERSTATUS4), order = 4 },
}
local ALLIANCE_SHOWN = {
    [ALLIANCE_ALDMERI_DOMINION] = { icon = "EsoUI/Art/Guild/guildBanner_icon_aldmeri.dds", name = zo_strformat("<<1>>", GetString(SI_ALLIANCE1)) },
    [ALLIANCE_DAGGERFALL_COVENANT] = { icon = "EsoUI/Art/Guild/guildBanner_icon_daggerfall.dds", name = zo_strformat("<<1>>", GetString(SI_ALLIANCE3)) },
    [ALLIANCE_EBONHEART_PACT] = { icon = "EsoUI/Art/Guild/guildBanner_icon_ebonheart.dds", name = zo_strformat("<<1>>", GetString(SI_ALLIANCE2)) },
}
local CLASS_SHOWN = {
    [1] = { icon = "EsoUI/Art/Icons/Class/class_dragonknight.dds", name = GetString(SI_FURYSGUILDTOOLSET_DRAGONKNIGHT) },
    [2] = { icon = "EsoUI/Art/Icons/Class/class_sorcerer.dds", name = GetString(SI_FURYSGUILDTOOLSET_SORCERER) },
    [3] = { icon = "EsoUI/Art/Icons/Class/class_nightblade.dds", name = GetString(SI_FURYSGUILDTOOLSET_NIGHTBLADE) },
    [4] = { icon = "EsoUI/Art/Icons/Class/class_warden.dds", name = GetString(SI_FURYSGUILDTOOLSET_WARDEN) },
    [5] = { icon = "EsoUI/Art/Icons/Class/class_necromancer.dds", name = GetString(SI_FURYSGUILDTOOLSET_NECROMANCER) },
    [6] = { icon = "EsoUI/Art/Icons/Class/class_templar.dds", name = GetString(SI_FURYSGUILDTOOLSET_TEMPLAR) },
    [117] = { icon = "EsoUI/Art/Icons/Class/class_arcanist.dds", name = GetString(SI_FURYSGUILDTOOLSET_ARCANIST) },
}
local CHAMPION_ICON = "EsoUI/Art/Champion/champion_icon.dds"
local MAX_LEVEL = 50
local function Icon(path, size)
    return string.format("|t%d:%d:%s|t", size, size, path)
end

local RANK_COLORS = { "D4AF37", "E06666", "C27BA0", "8E7CC3", "6FA8DC", "76A5AF", "93C47D", "B7B7B7", "999999", "888888" }

Members.defaults = {
    inactiveEnabled = false,   -- every feature starts turned off on a new install (Albert, 1.3.0)
    officerDays = 30,
    memberDays = 21,
    recruitDays = 14,
    alertOnLogin = false,
    alertOnScreen = true,    -- 2026.12.23.01: off = the login notice only goes to chat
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
    -- 2026.12.20.03 (Albert): old ranks of people who left or were kicked (Modules/RemovedMembers.lua).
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
    -- Rank dates logged by the History tab before this module existed.
    -- 2026.12.22.13: once the History log has been read (it is read in pieces after the load).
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
    -- 1.26.4: the Last promoted column is gone (Time at rank shows the same); its sort falls back.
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
    -- 2026.12.17.09: pending invites show at the bottom of the list, like the game roster.
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_INVITE_PLAYER_SUCCESSFUL, RosterChanged)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Members", EVENT_GUILD_INVITE_REMOVED, RosterChanged)
end

function Members:GetHistoryCategories()
    return { GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

function Members:OnHistoryEvent(guildId, category, info, isLive)
    local t = info.eventType
    -- 2026.12.20.03: the rank in each event too, for the old rank of people who leave.
    local rankName, rankId = info.rankName, info.rankId
    if rankName == GetString(SI_GUILD_HISTORY_DEFAULT_PARSED_TEXT) then rankName = nil end   -- a rank deleted since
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
            -- 2026.12.20.03: keep the rank they had when they left (Modules/RemovedMembers.lua).
            self:RememberFromHistory(guildId, name, ts, kickedBy, rec and rec.rank, rec and rec.rankId)
        end
        if rec and ts >= (rec.changed or 0) then members[name] = nil end
        return
    end
    rec = rec or {}
    members[name] = rec
    if kind == "join" and ts > (rec.joined or 0) then rec.joined = ts end
    if kind == "join" then self:NoteRejoin(guildId, name, ts) end   -- 2026.12.20.04: back after leaving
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
        if not U.IsPlayerInGuild(guildId) then
            self.sv.rankInfo[guildId] = nil
        else
            for name in pairs(members) do
                if not U.IsMember(guildId, name) then members[name] = nil end
            end
        end
    end
    -- 2026.12.20.03: who left or came back while you were away (Modules/RemovedMembers.lua).
    self:CheckRemovedAtLogin()
    -- The roster is loaded by now; give it a moment and report who is inactive.
    if self.sv.alertOnLogin then
        zo_callLater(function()
            local n = #self:GetInactive()
            if n > 0 then
                local text = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_BEEN_OFFLINE_LONGER_THAN_YOUR_LIMIT), n)
                -- 2026.12.23.01 (Albert Q252): "On screen" off keeps it in chat only
                if self.sv.alertOnScreen == false then
                    GT.Theme.Chat(text, nil, "alert")
                else
                    U.Alert(text)
                end
            end
        end, 5000)
    end
end

-- Roster ---------------------------------------------------------------------

-- Every member of a guild: { guildId, name, note, rankIndex, rankName, online, lastOnline, offlineSecs }
-- 1.27.0: read once per redraw of the window (the Members and Inactive tab buttons, the top
-- line and the rows all share it) instead of once for each of them.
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
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_SINCE_DAY), U.FormatDuration(GetTimeStamp() - rec.changed), FormatDay(rec.changed)), rec.changed
    end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_BEFORE_DAY), FormatDay(oldest)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

-- "120.4d (since 2026-07-28)" or "since before 2026-10-19" when we never saw them join.
function Members:DescribeJoined(member)
    local rec = self:GetRankInfo(member.guildId, member.name)
    if rec and rec.joined then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_SINCE_DAY), U.FormatDuration(GetTimeStamp() - rec.joined), FormatDay(rec.joined)), rec.joined
    end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_SINCE_BEFORE_DAY), FormatDay(oldest)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

function Members:DescribePromoted(member)
    local rec = self:GetRankInfo(member.guildId, member.name)
    if rec and rec.promoted then return FormatDay(rec.promoted), rec.promoted end
    local oldest = self.sv.oldest[member.guildId]
    return oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_NONE_SINCE_DAY), FormatDay(oldest)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN), nil
end

function Members:DescribeOnline(member)
    if member.online then return GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_DAY_DURATION_AGO), FormatDay(member.lastOnline), U.FormatDuration(member.offlineSecs))
end

-- 2026.12.11.09: the Guild drop-down takes several ticks. This is the one guild picked, or nil
-- for All guilds and for several (the list then has its Guild column); GuildShown answers for
-- each guild.
function Members:GetGuildFilter()
    return GT.Report.OneGuild(self.sv.filter.guildId)
end

function Members:GuildShown(guildId)
    return GT.Report.GuildShown(self.sv.filter.guildId, guildId)
end

-- Sorting and rank filter, shared by the Members and Inactive tabs.
-- filter.sort = column key, filter.desc = reversed, filter.groupRank = keep each rank together
-- (highest rank first) and sort inside it, filter.rank = "" for all ranks or one rank name.
function Members:SortList(list, filter, multiGuild)
    local sort, desc = filter.sort, filter.desc
    local now = GetTimeStamp()
    -- Someone with no join or rank change in history has had it longer than anyone we do know about,
    -- so they sort as just past the oldest roster event of their guild.
    local function Since(m, ts)
        if ts then return now - ts end
        local oldest = self.sv.oldest[m.guildId]
        return oldest and (now - oldest + 1) or -1
    end
    local function Value(m)
        if sort == "rank" then return m.rankIndex end
        if sort == "atrank" then local rec = self:GetRankInfo(m.guildId, m.name); return Since(m, rec and rec.changed) end
        if sort == "inguild" then local rec = self:GetRankInfo(m.guildId, m.name); return Since(m, rec and rec.joined) end
        if sort == "promoted" then local rec = self:GetRankInfo(m.guildId, m.name); return rec and rec.promoted or 0 end
        if sort == "offline" or sort == "lastonline" then return m.offlineSecs end
        if sort == "limit" then return m.limitDays or 0 end
        if sort == "guild" then return zo_strlower(U.GuildName(m.guildId)) end
        if sort == "note" then return zo_strlower(m.note or "") end
        -- 1.34.83 (Albert): the status column sorts by how long they have been offline. Online,
        -- away and do not disturb come first (in that order), then the shortest time offline.
        if sort == "status" then
            if m.online then local shown = STATUS_SHOWN[m.status]; return shown and shown.order or 0 end
            return 10 + (m.offlineSecs or 0)
        end
        if sort == "alliance" then local shown = ALLIANCE_SHOWN[m.alliance]; return shown and shown.name or "~" end
        if sort == "class" then local shown = CLASS_SHOWN[m.classId]; return shown and shown.name or "~" end
        if sort == "level" then return self:LevelValue(m) end
        if sort == "zone" then return (m.zone ~= "") and zo_strlower(m.zone) or "~" end
        return zo_strlower(m.name)
    end
    for _, m in ipairs(list) do m.sortValue = Value(m) end
    table.sort(list, function(a, b)
        if filter.groupRank then
            if multiGuild and a.guildId ~= b.guildId then return U.GuildName(a.guildId) < U.GuildName(b.guildId) end
            if a.rankIndex ~= b.rankIndex then return a.rankIndex < b.rankIndex end
        end
        local va, vb = a.sortValue, b.sortValue
        if va ~= vb then
            if desc then return va > vb end
            return va < vb
        end
        return zo_strlower(a.name) < zo_strlower(b.name)
    end)
end

-- 2026.12.11.09: filter.rank is "" (all), one rank name, or several: { [name] = true }.
function Members:RankMatches(filter, m)
    local rank = filter.rank
    local mine = zo_strlower(m.rankName or "")
    if type(rank) == "table" then
        for name in pairs(rank) do
            if zo_strlower(name) == mine then return true end
        end
        return next(rank) == nil
    end
    return (rank or "") == "" or mine == zo_strlower(rank)
end

-- Rank names across the guilds shown, highest rank first, for the rank filter menu.
function Members:GetRankNames(guildId)
    local names, seen = {}, {}
    local ids = guildId and { guildId } or U.GetGuildIds()
    local maxRanks = 0
    for _, id in ipairs(ids) do maxRanks = math.max(maxRanks, GetNumGuildRanks(id)) end
    for rankIndex = 1, maxRanks do
        for _, id in ipairs(ids) do
            if rankIndex <= GetNumGuildRanks(id) then
                local name = GetFinalGuildRankName(id, rankIndex)
                if not seen[zo_strlower(name)] then
                    seen[zo_strlower(name)] = true
                    names[#names + 1] = name
                end
            end
        end
    end
    return names
end

function Members:RankChoices(guildId)
    local choices = { { id = "", label = GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS) } }
    for _, name in ipairs(self:GetRankNames(guildId)) do choices[#choices + 1] = { id = name, label = name } end
    return choices
end

-- Footer drop-downs for the rank filter and grouping by rank.
-- 2026.12.11.08 (Albert: drop-downs instead of clicking through): Group is a drop-down now.
local GROUP_CHOICES = { { id = false, label = GetString(SI_FURYSGUILDTOOLSET_NONE_2) }, { id = true, label = GetString(SI_FURYSGUILDTOOLSET_RANK) } }
function Members:GetRankFooter(filter, guildId)
    return {
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANK_3), self:RankChoices(guildId), filter.rank or "",
            GetString(SI_FURYSGUILDTOOLSET_SHOW_ONLY_SOME_RANKS_RANKS_ARE),
            function(value) filter.rank = value end, true),
        GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GROUP_BY), GROUP_CHOICES, filter.groupRank == true,
            GetString(SI_FURYSGUILDTOOLSET_RANK_KEEPS_EACH_RANK_TOGETHER_SORTED),
            function(id) filter.groupRank = id end),
    }
end

-- 2026.12.11.08: Show replaces the Online only button. Saved as filter.show; before that,
-- hideOffline = true meant Online.
-- 2026.12.20.03: "Removed" lists people who left or were kicked, with their old rank (Modules/RemovedMembers.lua).
local SHOW_CHOICES = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYONE) }, { id = "offline", label = GetString(SI_PLAYERSTATUS4) }, { id = "online", label = GetString(SI_PLAYERSTATUS1) },
    { id = "removed", label = GetString(SI_FURYSGUILDTOOLSET_REMOVED) } }
function Members:ShowFilter()
    local f = self.sv.filter
    return f.show or (f.hideOffline and "online" or "all")
end

-- Header click: sort by that column, click again to reverse. Durations start longest first.
function Members:OnSortClicked(filter, key)
    if filter.sort == key then
        filter.desc = not filter.desc
    else
        filter.sort = key
        filter.desc = (key == "inguild" or key == "atrank" or key == "offline" or key == "lastonline" or key == "level")
    end
end

-- Rank filter, Show (everyone, online, offline) and the search box.
function Members:MemberMatches(m, search)
    local show = self:ShowFilter()
    if show == "removed" then return false end
    return self:RankMatches(self.sv.filter, m) and (show == "all" or (show == "online") == (m.online == true)) and (search == "" or zo_strlower(m.name):find(search, 1, true)
        or zo_strlower(m.note or ""):find(search, 1, true) or zo_strlower(m.rankName or ""):find(search, 1, true)
        or zo_strlower(m.zone or ""):find(search, 1, true) or zo_strlower(m.character or ""):find(search, 1, true)
        or zo_strlower(self:ClassName(m)):find(search, 1, true))
end

-- Returns the members the tab shows, sorted, plus how many members the picked guild(s) have in all.
function Members:GetVisibleMembers(searchText)
    local found = GT.Report:Cached("members:visible:" .. (searchText or ""), function()
        local list, total = self:BuildVisibleMembers(searchText)
        return { list = list, total = total }
    end)
    return found.list, found.total
end

function Members:BuildVisibleMembers(searchText)
    local guildId = self:GetGuildFilter()
    local list, total = {}, 0
    local search = zo_strlower(searchText or "")
    for _, id in ipairs(U.GetGuildIds()) do
        if self:GuildShown(id) then
            for _, m in ipairs(self:GetRoster(id)) do
                total = total + 1
                if self:MemberMatches(m, search) then
                    local rec = self:GetRankInfo(id, m.name)
                    m.changed = rec and rec.changed
                    list[#list + 1] = m
                end
            end
        end
    end
    self:SortList(list, self.sv.filter, not guildId)
    return list, total
end

-- Tab title: "Members (40)", or "Members (12/40)" while a filter or search hides some.
function Members:GetMembersTitle(searchText)
    local shown, total = 0, 0
    local search = zo_strlower(searchText or "")
    for _, id in ipairs(U.GetGuildIds()) do
        if self:GuildShown(id) then
            for _, m in ipairs(self:GetRoster(id)) do
                total = total + 1
                if self:MemberMatches(m, search) then shown = shown + 1 end
            end
        end
    end
    if shown == total then return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_3), total) end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_4), shown, total)
end

local function OneLine(text)
    return (tostring(text or ""):gsub("[\r\n\t]+", " "))
end

function Members:GetRankColor(rankIndex)
    return RANK_COLORS[math.min(rankIndex, #RANK_COLORS)]
end

-- 1.34.51: what the game's own roster shows about the member's character.
function Members:ClassName(m)
    local shown = CLASS_SHOWN[m.classId]
    return shown and shown.name or ""
end

function Members:AllianceName(m)
    local shown = ALLIANCE_SHOWN[m.alliance]
    return shown and shown.name or ""
end

function Members:StatusName(m)
    local shown = STATUS_SHOWN[m.status]
    return shown and shown.name or ""
end

-- Sorts like the game: by level up to 50, then by Champion Points.
function Members:LevelValue(m)
    local level = m.level or 0
    if level >= MAX_LEVEL then return MAX_LEVEL + (m.championPoints or 0) end
    return level
end

-- "CP icon 2,100" at level 50 with Champion Points, the plain level below that.
function Members:LevelCell(m)
    local level, points = m.level or 0, m.championPoints or 0
    if level >= MAX_LEVEL and points > 0 then return Icon(CHAMPION_ICON, 18) .. " " .. points end
    if level > 0 then return tostring(level) end
    return ""
end

function Members:LevelText(m)
    local level, points = m.level or 0, m.championPoints or 0
    if level >= MAX_LEVEL and points > 0 then return string.format(GetString(SI_LIBFURY_W_CP_N), points) end
    if level > 0 then return string.format(GetString(SI_FURYSGUILDTOOLSET_LEVEL_N), level) end
    return ""
end

-- Column layout of the Members tab; the Guild column only shows with "All guilds".
-- 1.34.51: the game roster's columns were added (status, alliance, rank icon, location, class,
-- level). The three icon columns have a small icon for a heading (head) and sort like the rest.
-- With "All guilds" the two time columns show only the length, so the Guild column still fits;
-- the dates are in the row's hover tip.
function Members:GetColumns()
    if self:ShowFilter() == "removed" then return self:RemovedColumns(not self:GetGuildFilter()) end
    local all = not self:GetGuildFilter()
    local timeWidth = all and 70 or 150
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_STATUS), head = Icon("EsoUI/Art/Contacts/social_status_online.dds:inheritcolor", 16), width = 22, sort = "status",
            tip = GetString(SI_FURYSGUILDTOOLSET_ONLINE_AWAY_DO_NOT_DISTURB_OR) },
        { title = GetString(SI_LIBFURY_W_ALLIANCE), head = Icon("EsoUI/Art/Guild/tabIcon_heraldry_up.dds:inheritcolor", 20), width = 22, sort = "alliance",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_ALLIANCE_OF_THE_CHARACTER_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 150, sort = "name" },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 125, sort = "rank" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LOCATION), width = 125, sort = "zone", tip = GetString(SI_FURYSGUILDTOOLSET_WHERE_THE_CHARACTER_THEY_ARE_ON) },
        { title = GetString(SI_LIBFURY_W_CLASS), head = Icon("EsoUI/Art/Icons/Class/class_dragonknight.dds:inheritcolor", 20), width = 22, sort = "class",
            tip = GetString(SI_FURYSGUILDTOOLSET_THE_CLASS_OF_THE_CHARACTER_THEY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 54, sort = "level", tip = GetString(SI_FURYSGUILDTOOLSET_LEVEL_OR_CHAMPION_POINTS_AT_LEVEL) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TIME_IN_GUILD), width = timeWidth, sort = "inguild", tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_TIME_AT_RANK), width = timeWidth, sort = "atrank", tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_HELD_THEIR) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE), width = 145, sort = "offline" },
    }
    if all then columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 100, sort = "guild" } end
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    -- No row buttons (everything is in the right-click menu), so the note gets the rest of the row.
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = math.max(80, 1140 - used), sort = "note" }
    return columns
end

function Members:GetMemberRow(m)
    local rec = self:GetRankInfo(m.guildId, m.name)
    local oldest = self.sv.oldest[m.guildId]
    local all = not self:GetGuildFilter()
    -- With "All guilds" the time columns are narrow: only the length (see GetColumns).
    local function Since(ts)
        if ts then
            if all then return U.FormatDuration(GetTimeStamp() - ts) end
            return U.FormatDuration(GetTimeStamp() - ts) .. "  |c" .. GT.Theme.HEX.SUB .. FormatDay(ts) .. "|r"
        end
        if all then return "|c" .. GT.Theme.HEX.SUB .. (oldest and (GetString(SI_FURYSGUILDTOOLSET_BEFORE)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) .. "|r" end
        return "|c" .. GT.Theme.HEX.SUB .. (oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_BEFORE_DAY), FormatDay(oldest)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) .. "|r"
    end
    local online = m.online and (GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW))
        or string.format(GetString(SI_FURYSGUILDTOOLSET_DURATION_AGO_DAY), U.FormatDuration(m.offlineSecs), FormatDay(m.lastOnline))
    local status, alliance, class = STATUS_SHOWN[m.status], ALLIANCE_SHOWN[m.alliance], CLASS_SHOWN[m.classId]
    local rankIcon = GetGuildRankSmallIcon(GetGuildRankIconIndex(m.guildId, m.rankIndex))
    local cells = {
        status and Icon(status.icon, 18) or "",
        alliance and Icon(alliance.icon, 20) or "",
        self:ReturningName(m.guildId, m.name),   -- 2026.12.20.04: gold with an icon for a returning member
        Icon(rankIcon, 18) .. " |c" .. self:GetRankColor(m.rankIndex) .. m.rankName .. "|r",
        m.zone,
        class and Icon(class.icon, 20) or "",
        self:LevelCell(m),
        Since(rec and rec.joined),
        Since(rec and rec.changed),
        online,
    }
    if all then cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r" end
    cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. OneLine(m.note) .. "|r"
    -- 2026.12.23.05 (full review D3): the hover text is worked out when the mouse comes over the
    -- row. It was written for every member on every redraw (2,500 texts with five full guilds).
    local function tooltip()
    local who = {}
    for _, part in ipairs({ m.character, self:LevelText(m), self:ClassName(m), self:AllianceName(m) }) do
        if part ~= "" then who[#who + 1] = part end
    end
    local text = table.concat({
        m.name .. " - " .. U.GuildName(m.guildId),
        string.format(GetString(SI_FURYSGUILDTOOLSET_STATUS_TEXT), self:StatusName(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_CHARACTER_TEXT), (#who > 0) and table.concat(who, ", ") or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LOCATION_TEXT), (m.zone ~= "") and m.zone or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_TEXT), self:DescribeJoined(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HELD_TIME), m.rankName, self:DescribeRankTime(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_PROMOTED_TEXT), self:DescribePromoted(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE_TEXT), m.online and GetString(SI_FURYSGUILDTOOLSET_ONLINE_NOW_2) or self:DescribeOnline(m)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_NOTE_TEXT), m.note ~= "" and m.note or GetString(SI_FURYSGUILDTOOLSET_NONE_3)),
    }, "\n")
    local oldRank = self:ReturningLine(m.guildId, m.name)
    if oldRank then text = text .. "\n" .. oldRank end
    return text
    end
    -- Offline members are drawn a bit faded so the ones online now stand out.
    local row = { cells = cells, tooltip = tooltip, faded = not m.online,
        key = m.name .. "|" .. m.guildId, sel = { name = m.name, guildId = m.guildId } }   -- 2026.12.11.09: Ctrl-click / Shift-click
    -- 2026.12.07.02 (Albert): your own row gets the items that work on yourself (Copy, Bank report).
    if m.name == GetDisplayName() then
        local items = GT.Report.ContactItems(m.name, { guildId = m.guildId })
        items[#items + 1] = self:NoteItem(m)   -- 2026.12.15.01: your own note too (nil = left out)
        return GT.Report.AddMenu(row, items)
    end
    -- 2026.12.22.01 (ESO Profiler): the menu is worked out when you right-click (it always has
    -- Whisper and Mail), not for every member on every redraw.
    return GT.Report.AddLazyMenu(row, function() return self:MemberItems(m, false) end, true)
end

-- Inactive -------------------------------------------------------------------

-- Default rule for a rank: the Guild Master isn't checked; ranks named "officer" (or rank 2 if
-- none is) use the officer limit; ranks named "recruit" (or the lowest rank if none is) use the
-- recruit limit; everyone else the member limit.
function Members:GetDefaultRule(guildId, rankIndex)
    if rankIndex == 1 then return RULE_OFF end
    local numRanks = GetNumGuildRanks(guildId)
    local anyRecruit, anyOfficer = false, false
    for i = 1, numRanks do
        local n = zo_strlower(GetFinalGuildRankName(guildId, i))
        if n:find("recruit", 1, true) then anyRecruit = true end
        if n:find("officer", 1, true) then anyOfficer = true end
    end
    local name = zo_strlower(GetFinalGuildRankName(guildId, rankIndex))
    if (anyOfficer and name:find("officer", 1, true)) or (not anyOfficer and rankIndex == 2 and numRanks > 2) then
        return RULE_OFFICER
    end
    if (anyRecruit and name:find("recruit", 1, true)) or (not anyRecruit and rankIndex == numRanks) then
        return RULE_RECRUIT
    end
    return RULE_MEMBER
end

function Members:GetRule(guildId, rankIndex)
    local rules = self.sv.rankRules[guildId]
    return (rules and rules[rankIndex]) or self:GetDefaultRule(guildId, rankIndex)
end

function Members:SetRule(guildId, rankIndex, rule)
    self.sv.rankRules[guildId] = self.sv.rankRules[guildId] or {}
    self.sv.rankRules[guildId][rankIndex] = rule
end

function Members:GetLimitDays(rule, guildId)
    local g = self:G(guildId)
    if rule == RULE_OFFICER then return g.officerDays end
    if rule == RULE_RECRUIT then return g.recruitDays end
    if rule == RULE_MEMBER then return g.memberDays end
    return nil
end

local function DismissKey(guildId, name)
    return tostring(guildId) .. ":" .. name
end

-- Members over their limit, in the guilds you get alerts from. A dismissed member comes back
-- once they have logged in again and gone over the limit again.
-- ESO guilds hold at most 500 members.
local GUILD_MAX_MEMBERS = 500

-- "Thieves Bane 487/500 (13 open)" for each guild the Inactive tab checks.
function Members:GetSlotSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            local used = GetNumGuildMembers(guildId)
            local open = GUILD_MAX_MEMBERS - used
            local color = open <= 10 and "FF6666" or "9FD49F"
            parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_C_OPEN), U.GuildName(guildId), used, GUILD_MAX_MEMBERS, color, open)
        end
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_SLOTS_LIST), table.concat(parts, ", "))
end

function Members:GetInactive()
    return GT.Report:Cached("members:inactive", function() return self:BuildInactive() end)
end

function Members:BuildInactive()
    local list = {}
    local me = GetDisplayName()
    local now = GetTimeStamp()
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) and self:G(guildId).inactiveEnabled then
            -- 2026.12.23.04 (full review B8): the day limit is worked out once per rank, not once
            -- per member, and the full row (character, zone, rank name) is only read for members
            -- over their limit. Five full guilds took about 100,000 calls; this takes under 8,000
            -- and gives the same list.
            local limit = {}   -- [rankIndex] = days, or false for a rank that is not checked
            for i = 1, GetNumGuildMembers(guildId) do
                local name, note, rankIndex, status, secsSinceLogoff = GetGuildMemberInfo(guildId, i)
                local days = limit[rankIndex]
                if days == nil then
                    days = self:GetLimitDays(self:GetRule(guildId, rankIndex), guildId) or false
                    limit[rankIndex] = days
                end
                if days and name ~= me and status == PLAYER_STATUS_OFFLINE and secsSinceLogoff > days * DAY then
                    local dismissedAt = self.sv.dismissed[DismissKey(guildId, name)]
                    if not dismissedAt or now - secsSinceLogoff > dismissedAt + 3600 then
                        local m = RosterRow(guildId, i, now, name, note, rankIndex, status, secsSinceLogoff)
                        m.limitDays = days
                        list[#list + 1] = m
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.offlineSecs ~= b.offlineSecs then return a.offlineSecs > b.offlineSecs end
        return a.name < b.name
    end)
    return list
end

-- What the Inactive tab shows: rank filter, then sorted (grouped by rank if chosen).
-- True when at least one ticked guild has inactivity alerts on.
function Members:AnyInactiveOn()
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) and self:G(guildId).inactiveEnabled then return true end
    end
    return false
end

function Members:GetVisibleInactive()
    local list = {}
    for _, m in ipairs(self:GetInactive()) do
        if self:RankMatches(self.sv.inactiveFilter, m) then list[#list + 1] = m end
    end
    self:SortList(list, self.sv.inactiveFilter, true)
    return list
end

function Members:GetInactiveColumns()
    return {
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 160, sort = "name" },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 115, sort = "rank" },
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 115, sort = "guild" },
        { title = GetString(SI_PLAYERSTATUS4), width = 70, sort = "offline", tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_OFFLINE) },
        { title = GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE), width = 95, sort = "lastonline" },
        { title = GetString(SI_FURYSGUILDTOOLSET_LIMIT), width = 45, sort = "limit", tip = GetString(SI_FURYSGUILDTOOLSET_THE_INACTIVITY_LIMIT_FOR_THEIR_RANK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_2), width = 150, sort = "inguild", tip = GetString(SI_FURYSGUILDTOOLSET_HOW_LONG_THEY_HAVE_BEEN_IN) },
        { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 312, sort = "note" },
    }
end

function Members:Dismiss(m)
    self.sv.dismissed[DismissKey(m.guildId, m.name)] = m.lastOnline
    GT.Report:RefreshIfShown()
end

-- 2026.12.14.07 (Albert): invite to group, the way the game's own guild roster does it
-- (TryGroupInviteByName with the character they're on). Online members only, not you, not
-- someone already in your group, and only while the game lets you change your group.
local function InGroup(name)
    local wanted = zo_strlower(name)
    for i = 1, GetGroupSize() do
        if zo_strlower(GetUnitDisplayName(GetGroupUnitTagByIndex(i))) == wanted then return true end
    end
    return false
end

local function CanGroupInvite(guildId, name)
    if name == GetDisplayName() or not IsGroupModificationAvailable() or InGroup(name) then return false end
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return false end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    local hasCharacter = GetGuildMemberCharacterInfo(guildId, index)
    return status ~= PLAYER_STATUS_OFFLINE and hasCharacter
end

local function GroupInvite(guildId, name)
    if not CanGroupInvite(guildId, name) then return false end
    local _, character = GetGuildMemberCharacterInfo(guildId, GetGuildMemberIndexFromDisplayName(guildId, name))
    TryGroupInviteByName(character, false, true)
    return true
end

-- 2026.12.15.01 (Albert): the rest of the game roster's right-click items. Edit note opens the
-- game's own Edit Note box (same guild note the roster shows); Promote/Demote go one rank
-- through the usual Set rank confirm; Tales of Tribute and Add friend work like the roster's.
local function EditNote(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), name, U.GuildName(guildId)) return end
    local _, note = GetGuildMemberInfo(guildId, index)
    ZO_Dialogs_ShowDialog("EDIT_NOTE", { displayName = name, note = note or "", changedCallback = function(displayName, newNote)
        local i = GetGuildMemberIndexFromDisplayName(guildId, displayName)   -- again: the roster can change while the box is open
        if not i then U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN_NOTHING_WAS), displayName, U.GuildName(guildId)) return end
        SetGuildMemberNote(guildId, i, newNote)
        zo_callLater(function() GT.Report:RefreshIfShown() end, 1000)
    end })
end

function Members:NoteItem(m)
    if not U.HasPermission(m.guildId, GUILD_PERMISSION_NOTE_EDIT) then return nil end
    return { label = GetString(SI_FURYSGUILDTOOLSET_EDIT_NOTE), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_EDIT_NOTE_BOX_GUILD_NOTE), m.name, U.GuildName(m.guildId)),
        fn = function() EditNote(m.guildId, m.name) end }
end

-- Promote / Demote one rank, only where your rank allows it (like the game's roster).
local function StepItems(m, done)
    local items = {}
    local cur = U.GetMemberRank(m.guildId, m.name)
    local mine = U.GetMemberRank(m.guildId, GetDisplayName())
    if not cur or not mine or cur <= mine then return items end
    if cur - 1 > mine and U.HasPermission(m.guildId, GUILD_PERMISSION_PROMOTE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_PROMOTE_ASKS_FIRST), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_UP_ONE_RANK_TO_RANK), GetFinalGuildRankName(m.guildId, cur - 1)),
            fn = function() A.SetRank(m.guildId, m.name, cur - 1, done) end }
    end
    if cur < GetNumGuildRanks(m.guildId) and U.HasPermission(m.guildId, GUILD_PERMISSION_DEMOTE) then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_ASKS_FIRST), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_DOWN_ONE_RANK_TO_RANK), GetFinalGuildRankName(m.guildId, cur + 1)),
            fn = function() A.SetRank(m.guildId, m.name, cur + 1, done) end }
    end
    -- 2026.12.17.05 (Albert, G9): the guild master hands the guild over, as on the game's roster
    -- (Promote on someone one rank below). Asks twice: ours first, then the game's own warning.
    if IsGuildRankGuildMaster(m.guildId, mine) and cur == mine + 1 then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MAKE_GUILD_MASTER_ASKS_TWICE),
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_MAKES_NAME_THE_GUILD_MASTER_OF), m.name, U.GuildName(m.guildId), GetFinalGuildRankName(m.guildId, cur)),
            fn = function()
                GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_MAKE_GUILD_MASTER), string.format(GetString(SI_FURYSGUILDTOOLSET_MAKE_THE_GUILD_MASTER_OF_YOU),
                    m.name, U.GuildName(m.guildId), GetFinalGuildRankName(m.guildId, cur)), GetString(SI_FURYSGUILDTOOLSET_CONTINUE), function()
                    if U.GetMemberRank(m.guildId, m.name) ~= cur then U.Print(GetString(SI_FURYSGUILDTOOLSET_S_RANK_CHANGED_NOTHING_WAS_DONE), m.name) return end
                    local icon = zo_iconFormat(ZO_GetAllianceSymbolIcon(GetGuildAlliance(m.guildId)), 24, 24)
                    ZO_Dialogs_ShowDialog("PROMOTE_TO_GUILDMASTER", { guildId = m.guildId, displayName = m.name },
                        { mainTextParams = { m.name, icon, U.GuildName(m.guildId), GetFinalGuildRankName(m.guildId, cur) } })
                end)
            end }
    end
    return items
end

-- Menu items shared by the Members and Inactive rows. Every change still asks for confirmation.
-- inactive: Inactive tab (they're offline, so no whisper; Kick counts as a kick for inactivity
-- and can send the "welcome back" mail).
function Members:MemberItems(m, inactive)
    local g = self:G(m.guildId)
    local days = tostring(math.floor(m.offlineSecs / DAY))
    local subject = zo_strformat(inactive and g.inactiveSubject or g.contactSubject, m.name, U.GuildName(m.guildId), days, m.limitDays or "")
    local text = zo_strformat(inactive and g.inactiveText or g.contactText, m.name, U.GuildName(m.guildId), days, m.limitDays or "")
    local done = function() GT.Report:RefreshIfShown() end
    local items = {}
    local function Add(item) items[#items + 1] = item end
    if inactive then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MAIL_THE_WE_MISS_YOU_TEXT), fn = function() A.Warn(m.name, subject, text, "mail") end })
        Add({ label = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_NAME), m.name), fn = function() A.Warn(m.name, "", "", "mail") end })
        Add(GT.Report.CopyItem(m.name))
        Add(GT.Report.TravelItem(m.name))
        Add(GT.Report.HouseItem(m.name))
    else
        for _, item in ipairs(GT.Report.ContactItems(m.name, { noRemove = true, guildId = m.guildId })) do Add(item) end
        if m.online and m.name ~= GetDisplayName() and IsGroupModificationAvailable() and not InGroup(m.name) then   -- full check at the click
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GROUP), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_GROUP_INVITE), m.name),
                fn = function() GroupInvite(m.guildId, m.name) end })
        end
        if m.online and not ZO_IsTributeLocked() then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_TALES_OF_TRIBUTE), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_TALES_OF_TRIBUTE_INVITE), m.name),
                fn = function() InviteToTributeByDisplayName(m.name) end })
        end
        if not IsFriend(m.name) then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_ADD_FRIEND), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_FRIEND_REQUEST_BOX_FOR), m.name),
                fn = function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = m.name }) end })
        end
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_WHISPER_THE_CONTACT_TEXT), fn = function() A.Warn(m.name, subject, text, "whisper") end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MAIL_THE_CONTACT_TEXT), fn = function() A.Warn(m.name, subject, text, "mail") end })
        -- 2026.12.11.12 (Albert): the join welcome again, for when Enter was missed. Only for
        -- guilds with welcomes turned on (Guild Toolset - Recruiting settings > New members).
        local welcome = GT.Recruit:WelcomeFor(m.guildId)
        if welcome and zo_strtrim(welcome.text or "") ~= "" then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN_CHAT), m.name, U.GuildName(m.guildId)),
                fn = function() GT.Recruit:WelcomeInChat(m.guildId, m.name, true) end })
        end
        if #GT.Raffle:GiftRaffles() > 0 then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_GIVE_RAFFLE_TICKETS), submenu = function() return GT.Raffle:GiftEntries(m.name) end })
        end
    end
    local note = self:NoteItem(m)
    if note then Add(note) end
    for _, item in ipairs(StepItems(m, done)) do Add(item) end
    local oldRank = m.rankIndex and self:OldRankItem(m)
    if oldRank then Add(oldRank) end
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK), submenu = function() return A.RankEntries(m.guildId, m.name, done) end })
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST), divider = true, fn = function()
        A.Kick(m.guildId, m.name, false, nil, done, inactive and { days = math.floor(m.offlineSecs / DAY), limitDays = m.limitDays } or nil)
    end })
    Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST), fn = function() A.Kick(m.guildId, m.name, true, g.removeNote, done) end })
    if inactive then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_UNTIL_THEY_LOG_IN_AND), fn = function() self:Dismiss(m) end })
    end
    return items
end

-- 2026.12.19.08 (Albert): the member items on names in the Events tab too. The Events menu
-- already has Whisper, Invite, Mail, Copy, Set rank and Kick, so these are the rest of the
-- Members tab's items. EventItems: the ones that don't depend on a guild. EventGuildItems: Edit
-- note, Promote, Demote, Make guild master and Say welcome, for each of your guilds they are in
-- (with the guild's name after the label when there is more than one). Every change still asks.
local function MemberIn(guildId, name)
    local index = GetGuildMemberIndexFromDisplayName(guildId, name)
    if not index then return nil end
    local _, _, _, status = GetGuildMemberInfo(guildId, index)
    return { guildId = guildId, name = name, online = status ~= PLAYER_STATUS_OFFLINE, offlineSecs = 0 }
end

local function TheirGuilds(name)
    local found = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        local m = MemberIn(guildId, name)
        if m then found[#found + 1] = m end
    end
    return found
end

function Members:EventItems(name)
    if not name or name == "" or name == GetDisplayName() then return {} end
    local items = {}
    local function Add(item) if item then items[#items + 1] = item end end
    local online = false
    for _, m in ipairs(TheirGuilds(name)) do online = online or m.online end
    if online and not ZO_IsTributeLocked() then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_TALES_OF_TRIBUTE), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_SENDS_NAME_A_TALES_OF_TRIBUTE_INVITE), name),
            fn = function() InviteToTributeByDisplayName(name) end })
    end
    if not IsFriend(name) then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_ADD_FRIEND), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_FRIEND_REQUEST_BOX_FOR), name),
            fn = function() ZO_Dialogs_ShowDialog("REQUEST_FRIEND", { name = name }) end })
    end
    Add(GT.Report.TravelItem(name))
    Add(GT.Report.HouseItem(name))
    Add(GT.BankReport.MenuItem(name))
    if #GT.Raffle:GiftRaffles() > 0 then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_GIVE_RAFFLE_TICKETS), submenu = function() return GT.Raffle:GiftEntries(name) end })
    end
    return items
end

function Members:EventGuildItems(name)
    if not name or name == "" or name == GetDisplayName() then return {} end
    local guilds = TheirGuilds(name)
    local items = {}
    local done = function() GT.Report:RefreshIfShown() end
    for _, m in ipairs(guilds) do
        local suffix = #guilds > 1 and (" (" .. U.GuildName(m.guildId) .. ")") or ""
        local function Add(item)
            if not item then return end
            item.label = item.label .. suffix
            items[#items + 1] = item
        end
        local welcome = GT.Recruit:WelcomeFor(m.guildId)
        if welcome and zo_strtrim(welcome.text or "") ~= "" then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SAY_WELCOME_IN_GUILD_CHAT), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_GUILD_S_WELCOME_FOR_IN_CHAT), name, U.GuildName(m.guildId)),
                fn = function() GT.Recruit:WelcomeInChat(m.guildId, name, true) end })
        end
        Add(self:NoteItem(m))
        for _, item in ipairs(StepItems(m, done)) do Add(item) end
    end
    return items
end

-- Short "In guild" cell for the Inactive tab: "120.4d", or "before 2026-10-19" in grey.
function Members:InGuildCell(m)
    local rec = self:GetRankInfo(m.guildId, m.name)
    if rec and rec.joined then return U.FormatDuration(GetTimeStamp() - rec.joined) end
    local oldest = self.sv.oldest[m.guildId]
    return "|c" .. GT.Theme.HEX.SUB .. (oldest and string.format(GetString(SI_FURYSGUILDTOOLSET_BEFORE_DAY), FormatDay(oldest)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) .. "|r"
end

function Members:GetInactiveRow(m)
    local cells = {
        m.name,
        "|c" .. self:GetRankColor(m.rankIndex) .. m.rankName .. "|r",
        "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r",
        "|c" .. GT.Theme.HEX.ORANGE .. U.FormatDuration(m.offlineSecs) .. "|r",
        FormatDay(m.lastOnline),
        m.limitDays .. "d",
        self:InGuildCell(m),
        "|c" .. GT.Theme.HEX.SUB .. OneLine(m.note) .. "|r",
    }
    -- 2026.12.23.05 (full review D3): worked out when the mouse comes over the row
    local function tooltip()
        return table.concat({
            m.name .. " - " .. U.GuildName(m.guildId),
            string.format(GetString(SI_FURYSGUILDTOOLSET_IN_GUILD_TEXT), self:DescribeJoined(m)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_HELD_TIME), m.rankName, self:DescribeRankTime(m)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_ONLINE_TEXT), FormatDay(m.lastOnline)),
            string.format(GetString(SI_FURYSGUILDTOOLSET_NOTE_TEXT), m.note ~= "" and m.note or GetString(SI_FURYSGUILDTOOLSET_NONE_3)),
        }, "\n")
    end
    return GT.Report.AddLazyMenu({ cells = cells, tooltip = tooltip }, function() return self:MemberItems(m, true) end, true)
end

-- Tabs -----------------------------------------------------------------------

function Members:MembersTabRows(tab)
    if self:ShowFilter() == "removed" then return self:RemovedRows(tab.searchText, false, not self:GetGuildFilter()) end
    local rows = {}
    for _, m in ipairs(self:GetVisibleMembers(tab.searchText)) do rows[#rows + 1] = self:GetMemberRow(m) end
    for _, row in ipairs(self:InviteeRows(tab.searchText)) do rows[#rows + 1] = row end
    return rows
end

-- 2026.12.17.09 (Albert): invites they haven't answered yet, greyed at the bottom like the game
-- roster's "Pending Invite" rows. Hidden with Show: Online, and when a rank filter leaves out the
-- rank they were invited at. Not counted as members anywhere.
function Members:GetInvitees(searchText)
    local list = {}
    if self:ShowFilter() == "online" or self:ShowFilter() == "removed" then return list end
    local search = zo_strlower(searchText or "")
    for _, guildId in ipairs(U.GetGuildIds()) do
        if self:GuildShown(guildId) then
            for i = 1, GetNumGuildInvitees(guildId) do
                local name, rankIndex = GetGuildInviteeInfo(guildId, i)
                local m = { guildId = guildId, name = name, rankIndex = rankIndex, rankName = GetFinalGuildRankName(guildId, rankIndex) }
                if self:RankMatches(self.sv.filter, m) and (search == "" or zo_strlower(name):find(search, 1, true)
                    or (GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITE)):find(search, 1, true)) then
                    list[#list + 1] = m
                end
            end
        end
    end
    table.sort(list, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    return list
end

function Members:InviteeRows(searchText)
    local rows = {}
    local all = not self:GetGuildFilter()
    for _, m in ipairs(self:GetInvitees(searchText)) do
        local cells = { "", "", "|c" .. GT.Theme.HEX.MUTED .. m.name .. "|r", GetString(SI_FURYSGUILDTOOLSET_PENDING_INVITE_2), "", "", "", "", "", "" }
        if all then cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r" end
        cells[#cells + 1] = ""
        local row = { cells = cells, faded = true,
            tooltip = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITED_HASN_T_ANSWERED_YET_JOINS), m.name, U.GuildName(m.guildId), m.rankName) }
        local items = {}
        if U.HasPermission(m.guildId, GUILD_PERMISSION_REMOVE) then
            items[1] = { label = GetString(SI_FURYSGUILDTOOLSET_CANCEL_INVITE_ASKS_FIRST), tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_BACK_THE_INVITE_TO_GUILD), U.GuildName(m.guildId)),
                fn = function() GT.Recruit:AppUninvite(m.guildId, m.name) end }
        end
        for _, item in ipairs(GT.Report.ContactItems(m.name, { guildId = m.guildId, noRemove = true })) do items[#items + 1] = item end
        rows[#rows + 1] = GT.Report.AddMenu(row, items)
    end
    return rows
end

-- 2026.12.11.09: what the "N selected" button offers on the Members tab. list = { { name =,
-- guildId = }, ... }. Rank and kick work on one guild at a time, ask first with the names, and
-- then go one member at a time (GT.Report:RunBulk).
function Members:BulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    -- 2026.12.14.07: group invites work across guilds (one per person, 1.5 s apart).
    local invite = {}
    for _, entry in ipairs(list) do
        if CanGroupInvite(entry.guildId, entry.name) then invite[#invite + 1] = entry end
    end
    if #invite > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_INVITE_TO_GROUP_2), #invite),
            tip = GetString(SI_FURYSGUILDTOOLSET_SENDS_A_GROUP_INVITE_TO_EACH),
            fn = function()
                GT.Report:RunBulk(GT.Report:GetTab("members"), GetString(SI_FURYSGUILDTOOLSET_GROUP_INVITES), invite, function(entry)
                    return GroupInvite(entry.guildId, entry.name)
                end)
            end }
    end
    local guildId = list[1] and list[1].guildId
    for _, entry in ipairs(list) do
        if entry.guildId ~= guildId then guildId = nil break end
    end
    if not guildId then
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK_AND_KICK_PICK_ROWS), fn = function()
            U.Print(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_AND_KICK_WORK_ON))
        end }
        return items
    end
    local mine = U.GetMemberRank(guildId, GetDisplayName())
    if not mine then return items end
    if U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE) or U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE) then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_OF), #list), submenu = function()
            local entries = {}
            for rankIndex = mine + 1, GetNumGuildRanks(guildId) do
                local index = rankIndex
                entries[#entries + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_ASKS_FIRST), GetFinalGuildRankName(guildId, index)),
                    callback = function() self:BulkSetRank(guildId, list, index) end }
            end
            if #entries == 0 then entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_NO_RANK_BELOW_YOURS), callback = function() end, disabled = true } end
            return entries
        end }
    end
    if U.HasPermission(guildId, GUILD_PERMISSION_REMOVE) then
        items[#items + 1] = { divider = true, label = string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_ASKS_FIRST), #list, U.GuildName(guildId)),
            fn = function() self:BulkKick(guildId, list) end }
    end
    return items
end

-- The picked members you can act on: still members, below your rank, not yourself.
local function BulkTargets(guildId, list, keep)
    local mine = U.GetMemberRank(guildId, GetDisplayName())
    local targets = {}
    for _, entry in ipairs(list) do
        local theirs = U.GetMemberRank(guildId, entry.name)
        if mine and theirs and theirs > mine and entry.name ~= GetDisplayName() and (not keep or keep(theirs)) then
            targets[#targets + 1] = entry
        end
    end
    return targets
end

function Members:BulkSetRank(guildId, list, rankIndex)
    local canUp = U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE)
    local canDown = U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE)
    local function Allowed(theirs)
        if theirs == rankIndex then return false end
        if rankIndex < theirs then return canUp end
        return canDown
    end
    local targets = BulkTargets(guildId, list, Allowed)
    local rankName = GetFinalGuildRankName(guildId, rankIndex)
    if #targets == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_SET), rankName)
        return
    end
    local skipped = #list - #targets
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SET_GUILD_RANK),
        string.format(GetString(SI_FURYSGUILDTOOLSET_SET_MEMBERS_IN_TO_THEY_ARE_DONE),
            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_MEMBER_ONE or SI_FURYSGUILDTOOLSET_N_MEMBERS_MANY), #targets), U.GuildName(guildId), rankName, GT.Report.NameList(targets),
            skipped > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_ALREADY_THAT_RANK_AT), skipped) or "",
            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
        GetString(SI_FURYSGUILDTOOLSET_SET_RANK), function()
            GT.Report:RunBulk(GT.Report:GetTab("members"), string.format(GetString(SI_FURYSGUILDTOOLSET_SET_RANK_TO_RANK), rankName), targets, function(entry)
                local theirs = U.GetMemberRank(guildId, entry.name)
                if not theirs or not Allowed(theirs) then return false end
                GuildSetRank(guildId, entry.name, rankIndex)
                return true
            end)
        end)
end

function Members:BulkKick(guildId, list)
    local targets = BulkTargets(guildId, list)
    if #targets == 0 then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOBODY_YOU_PICKED_CAN_BE_KICKED), U.GuildName(guildId))
        return
    end
    local skipped = #list - #targets
    -- 2026.12.17.02: members with a guild note are listed with it, so nobody on vacation gets kicked by mistake.
    local notes = {}
    for _, entry in ipairs(targets) do
        local note = GT.Actions.MemberNote(guildId, entry.name)
        if note ~= "" then notes[#notes + 1] = entry.name .. ": " .. note end
    end
    if #notes > 8 then
        local more = #notes - 8
        for i = #notes, 9, -1 do notes[i] = nil end
        notes[9] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_WITH_A_NOTE), more)
    end
    local noteText = (#notes > 0) and string.format(GetString(SI_FURYSGUILDTOOLSET_THESE_HAVE_A_MEMBER_NOTE_READ_NOTES), table.concat(notes, "\n")) or ""
    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD), U.GuildName(guildId)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_MEMBERS_FROM_NO_MAIL_IS_SENT),
            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_MEMBER_ONE or SI_FURYSGUILDTOOLSET_N_MEMBERS_MANY), #targets), U.GuildName(guildId), GT.Report.NameList(targets),
            skipped > 0 and string.format(GetString(SI_FURYSGUILDTOOLSET_LEFT_OUT_AT_OR_ABOVE_YOUR), skipped) or "", noteText,
            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_N), #targets), function()
            GT.Report:RunBulk(GT.Report:GetTab("members"), string.format(GetString(SI_FURYSGUILDTOOLSET_KICK_FROM_GUILD), U.GuildName(guildId)), targets, function(entry)
                local theirs = U.GetMemberRank(guildId, entry.name)
                local mine = U.GetMemberRank(guildId, GetDisplayName())
                if not theirs or not mine or theirs <= mine then return false end
                GuildRemove(guildId, entry.name)
                return true
            end)
        end, nil, "danger")
end

function Members:MembersTabExportLines(tab)
    if self:ShowFilter() == "removed" then return self:RemovedExportLines(tab.searchText) end
    local lines = { "Guild\tMember\tRank\tStatus\tCharacter\tAlliance\tClass\tLevel\tChampion Points\tLocation\tIn guild since\tDays in guild\tAt rank since\tDays at rank\tLast promoted\tLast online\tDays offline\tNote" }
    local now = GetTimeStamp()
    for _, m in ipairs(self:GetVisibleMembers(tab.searchText)) do
        local rec = self:GetRankInfo(m.guildId, m.name)
        local oldest = self.sv.oldest[m.guildId]
        local since = (rec and rec.changed) and FormatDay(rec.changed) or (oldest and ("before " .. FormatDay(oldest)) or "")
        local daysAt = (rec and rec.changed) and string.format("%.1f", (now - rec.changed) / DAY) or ""
        local joined = (rec and rec.joined) and FormatDay(rec.joined) or (oldest and ("before " .. FormatDay(oldest)) or "")
        local daysIn = (rec and rec.joined) and string.format("%.1f", (now - rec.joined) / DAY) or ""
        local promoted = (rec and rec.promoted) and FormatDay(rec.promoted) or ""
        lines[#lines + 1] = table.concat({ U.GuildName(m.guildId), m.name, m.rankName, self:StatusName(m), m.character,
            self:AllianceName(m), self:ClassName(m), m.level or 0, m.championPoints or 0, m.zone, joined, daysIn, since, daysAt, promoted,
            m.online and "online" or FormatDay(m.lastOnline), string.format("%.1f", m.offlineSecs / DAY), OneLine(m.note) }, "\t")
    end
    return lines
end

function Members:InactiveTabRows()
    local rows = {}
    for _, m in ipairs(self:GetVisibleInactive()) do rows[#rows + 1] = self:GetInactiveRow(m) end
    return rows
end

function Members:InactiveTabExportLines()
    local lines = { "Guild\tMember\tRank\tLast online\tDays offline\tLimit (days)\tIn guild since\tDays in guild\tNote" }
    local now = GetTimeStamp()
    for _, m in ipairs(self:GetVisibleInactive()) do
        local rec = self:GetRankInfo(m.guildId, m.name)
        local oldest = self.sv.oldest[m.guildId]
        local joined = (rec and rec.joined) and FormatDay(rec.joined) or (oldest and ("before " .. FormatDay(oldest)) or "")
        local daysIn = (rec and rec.joined) and string.format("%.1f", (now - rec.joined) / DAY) or ""
        lines[#lines + 1] = table.concat({ U.GuildName(m.guildId), m.name, m.rankName, FormatDay(m.lastOnline),
            string.format("%.1f", m.offlineSecs / DAY), m.limitDays, joined, daysIn, OneLine(m.note) }, "\t")
    end
    return lines
end

function Members:MembersTabSummary(membersTab)
    if self:ShowFilter() == "removed" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVED_SUMMARY), GT.Report.GuildsText(self.sv.filter.guildId), #self:GetRemovedList(membersTab.searchText))
    end
    local invites = #self:GetInvitees(membersTab.searchText)
    local pending = invites > 0 and string.format(GetString(invites == 1 and SI_FURYSGUILDTOOLSET_N1_PENDING_INVITE_AT_THE_BOTTOM or SI_FURYSGUILDTOOLSET_N_PENDING_INVITES_AT_THE_BOTTOM), invites) or ""
    return string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_CLICK_A_COLUMN_HEADER_TO),
        GT.Report.GuildsText(self.sv.filter.guildId), #self:GetVisibleMembers(membersTab.searchText), pending)
end

function Members:InactiveTabSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            local g = self:G(guildId)
            if g.inactiveEnabled then
                parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OFFICERS_D_MEMBERS_D_RECRUITS_D), U.GuildName(guildId),
                    g.officerDays, g.memberDays, g.recruitDays)
            else
                parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_OFF), U.GuildName(guildId))
            end
        end
    end
    if #parts == 0 then return "" end   -- no guild ticked: the tab says so itself
    return string.format(GetString(SI_FURYSGUILDTOOLSET_LIMITS), self:GetSlotSummary(), table.concat(parts, "; "))
end

function Members:RegisterTabs()
    local membersTab
    membersTab = {
        id = "members",
        title = function() return self:GetMembersTitle(membersTab.searchText) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_IN_YOUR_GUILDS_STATUS_ALLIANCE),
        searchable = true,
        selectable = true,   -- 2026.12.11.09: Ctrl-click / Shift-click picks several members
        GetBulkItems = function(list) return self:BulkItems(list) end,
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_MEMBERS_MATCH_CLEAR_THE_SEARCH),
        columns = function() return self:GetColumns() end,
        sortKey = function() return self.sv.filter.sort, self.sv.filter.desc end,
        OnSort = function(key) self:OnSortClicked(self.sv.filter, key) end,
        GetSummary = function() return self:MembersTabSummary(membersTab) end,
        GetRows = function() return self:MembersTabRows(membersTab) end,
        GetExportLines = function() return self:MembersTabExportLines(membersTab) end,
        footer = function()
            local guildId = self:GetGuildFilter()
            local footer = {
                GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_CHOICES, self:ShowFilter(),
                    GetString(SI_FURYSGUILDTOOLSET_EVERYONE_OR_ONLY_MEMBERS_WHO_ARE),
                    function(id) self.sv.filter.show = id end),
            }
            for _, b in ipairs(self:GetRankFooter(self.sv.filter, guildId)) do footer[#footer + 1] = b end
            footer[#footer + 1] = GT.Report.GuildChoiceButton(self.sv.filter.guildId, GetString(SI_FURYSGUILDTOOLSET_PICK_WHICH_GUILDS_TO_SHOW),
                function(value) self.sv.filter.guildId = value end, true)
            -- 2026.12.20.02 (Albert: "add member" on the Members tab): the game's own guild invite
            -- box, same as the Recruit tab's Invite button, for the guild shown (Recruit's guild when
            -- several are shown).
            local invite = GT.Recruit:InviteButton(guildId)
            invite.label = GetString(SI_FURYSGUILDTOOLSET_ADD_MEMBER)
            footer[#footer + 1] = invite
            -- 1.34.0: waiting anniversary congratulations (Modules/Milestones.lua).
            local congrats = GT.Milestones:FooterButton()
            if congrats then table.insert(footer, 1, congrats) end
            return footer
        end,
    }
    GT.Report:RegisterTab(membersTab)

    GT.Report:RegisterTab({
        id = "inactive",
        searchable = "rows",   -- 2026.12.11.08: search box on every list tab
            GetOffText = function() return GT:FeatureOffText(self:AnyInactiveOn(), GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS_ON_THE_GUILD_RULES), true) end,
        tip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_WHO_HAVE_BEEN_OFFLINE_LONGER),
        title = function() return string.format(GetString(SI_FURYSGUILDTOOLSET_INACTIVE), #self:GetInactive()) end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_LISTS_MEMBERS_WHO_HAVE_BEEN_OFFLINE),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_A_MEMBER_TO_MAIL),
            GetString(SI_FURYSGUILDTOOLSET_LIMITS_30_DAYS_FOR_OFFICERS_21),
        },
        emptyText = GetString(SI_FURYSGUILDTOOLSET_NO_ONE_IS_OVER_THEIR_LIMIT),
        columns = function() return self:GetInactiveColumns() end,
        sortKey = function() return self.sv.inactiveFilter.sort, self.sv.inactiveFilter.desc end,
        OnSort = function(key) self:OnSortClicked(self.sv.inactiveFilter, key) end,
        GetSummary = function() return self:InactiveTabSummary() end,
        GetRows = function() return self:InactiveTabRows() end,
        GetExportLines = function() return self:InactiveTabExportLines() end,
        footer = function()
            local footer = self:GetRankFooter(self.sv.inactiveFilter, nil)
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_SHOWN), tip = GetString(SI_FURYSGUILDTOOLSET_HIDES_EVERYONE_LISTED_UNTIL_THEY_LOG), fn = function()
                local list = self:GetVisibleInactive()
                if #list == 0 then return end
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_DISMISS_INACTIVE), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_HIDE_THE_SHOWN_UNTIL_THEY_LOG), #list), function()
                    for _, m in ipairs(list) do self.sv.dismissed[DismissKey(m.guildId, m.name)] = m.lastOnline end
                    GT.Report:RefreshIfShown()
                end)
            end }
            footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SHOW_DISMISSED_AGAIN), tip = GetString(SI_FURYSGUILDTOOLSET_BRINGS_BACK_EVERYONE_YOU_DISMISSED), fn = function()
                self.sv.dismissed = {}
                GT.Report:RefreshIfShown()
            end }
            return footer
        end,
    })
end

-- Settings -------------------------------------------------------------------

function Members:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ALERT_AT_LOGIN), tooltip = GetString(SI_FURYSGUILDTOOLSET_TELL_ME_AT_LOGIN_HOW_MANY),
          getFunc = LibFury.SvGet(sv, "alertOnLogin"), setFunc = LibFury.SvSet(sv, "alertOnLogin"), default = defaults.alertOnLogin },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN), tooltip = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_ALERT_ON_SCREEN_TIP),
          getFunc = function() return sv.alertOnScreen ~= false end, setFunc = function(value) sv.alertOnScreen = value end,
          disabled = function() return not sv.alertOnLogin end, default = defaults.alertOnScreen },
        -- 2026.12.20.03 (Albert): old ranks of people who left; Members tab Show: Removed lists them.
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_TELL_ME_WHEN_A_REMOVED_MEMBER_COMES_BACK), tooltip = GetString(SI_FURYSGUILDTOOLSET_A_CHAT_LINE_WHEN_SOMEONE_WHO_LEFT),
          getFunc = LibFury.SvGet(sv, "returnAlert"), setFunc = LibFury.SvSet(sv, "returnAlert"), default = defaults.returnAlert },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_LIMITS_THE_LIMIT_FOR_EACH) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_5)),
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_AND_INACTIVITY), state = function() return self:AnyInactiveOn() end, controls = controls }
end

-- One guild's inactivity settings and rank rules, inside that guild's Rules submenu.
function Members:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local function Refresh() GT.Report:RefreshIfShown() end
    local list = {
        { type = "header", name = "Inactive members" },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_ALERTS), getFunc = function() return g.inactiveEnabled end,
          setFunc = function(v) g.inactiveEnabled = v; Refresh() end, default = defaults.inactiveEnabled },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_OFFICER_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.officerDays end, setFunc = function(v) g.officerDays = v; Refresh() end, default = defaults.officerDays,
          disabled = function() return not g.inactiveEnabled end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_MEMBER_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.memberDays end, setFunc = function(v) g.memberDays = v; Refresh() end, default = defaults.memberDays,
          disabled = function() return not g.inactiveEnabled end },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_RECRUIT_LIMIT_DAYS_OFFLINE), min = 1, max = 180, step = 1,
          getFunc = function() return g.recruitDays end, setFunc = function(v) g.recruitDays = v; Refresh() end, default = defaults.recruitDays,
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
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_MEMBERS_TAB_MESSAGE), isMultiline = true, getFunc = LibFury.SvGet(g, "contactText"),
          setFunc = LibFury.SvSet(g, "contactText"), default = defaults.contactText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_TAB_SUBJECT), getFunc = LibFury.SvGet(g, "inactiveSubject"),
          setFunc = LibFury.SvSet(g, "inactiveSubject"), default = defaults.inactiveSubject },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVE_TAB_MESSAGE), isMultiline = true, getFunc = LibFury.SvGet(g, "inactiveText"),
          setFunc = LibFury.SvSet(g, "inactiveText"), default = defaults.inactiveText },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_REASON_KICK_AND_BLACKLIST), tooltip = GetString(SI_FURYSGUILDTOOLSET_FILLED_INTO_THE_REASON_BOX_WHEN),
          getFunc = LibFury.SvGet(g, "removeNote"), setFunc = LibFury.SvSet(g, "removeNote"), default = defaults.removeNote },
        { type = "header", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_WHEN_YOU_KICK_OR_BLACKLIST) },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_SENT_IN_THE_BACKGROUND_AFTER_YOU) },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_MEMBERS_KICKED_FOR_INACTIVITY), tooltip = GetString(SI_FURYSGUILDTOOLSET_KICK_ON_THE_INACTIVE_TAB_MAILS),
          getFunc = LibFury.SvGet(g, "kickMail"), setFunc = LibFury.SvSet(g, "kickMail"), default = defaults.kickMail },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NAME_GUILD_DAYS_OFFLINE_THEIR_LIMIT_2) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_KICK_SUBJECT), getFunc = LibFury.SvGet(g, "kickSubject"),
          setFunc = LibFury.SvSet(g, "kickSubject"), default = defaults.kickSubject, disabled = function() return not g.kickMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_INACTIVITY_KICK_MESSAGE), isMultiline = true, getFunc = LibFury.SvGet(g, "kickText"),
          setFunc = LibFury.SvSet(g, "kickText"), default = defaults.kickText, disabled = function() return not g.kickMail end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_MAIL_MEMBERS_YOU_BLACKLIST), tooltip = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_OR_BLACKLIST_MAILS),
          getFunc = LibFury.SvGet(g, "blacklistMail"), setFunc = LibFury.SvSet(g, "blacklistMail"), default = defaults.blacklistMail },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_NAME_GUILD_THE_REASON) },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_SUBJECT), getFunc = LibFury.SvGet(g, "blacklistSubject"),
          setFunc = LibFury.SvSet(g, "blacklistSubject"), default = defaults.blacklistSubject, disabled = function() return not g.blacklistMail end },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_MESSAGE), isMultiline = true, getFunc = LibFury.SvGet(g, "blacklistText"),
          setFunc = LibFury.SvSet(g, "blacklistText"), default = defaults.blacklistText, disabled = function() return not g.blacklistMail end },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
    for _, control in ipairs(texts) do controls[#controls + 1] = control end
end
