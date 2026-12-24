-- Removed members (2026.12.20.03, Albert: "track the guild rank of people removed from guild. We
-- remove inactive accounts and sometimes they come back and I would like to know their rank so I
-- can restore it").
--
-- How the old rank is known:
--   * lastRank: the rank of every current member, saved at login and kept up to date by the
--     roster events. When someone leaves or is kicked (seen live, or found missing at the next
--     login), their saved rank is kept in `removed`.
--   * Roster history (LibHistoire and the History tab log): joins, promotions and demotions carry
--     the rank, so people who left before this existed still get their last rank when the history
--     we have shows it.
-- The game gives rank ids that stay the same when a rank is renamed or moved; the name at the
-- time is kept too, for a rank that was deleted since.
-- Nothing changes on its own: "Give back old rank" asks first (Albert's report-only rule).

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local Members = GT:GetModule("members")

-- 2026.12.20.04 (Albert: "something to draw attention that the person who just joined is a
-- returning member"): for this many days after they rejoin, their name is gold with the game's
-- returning player icon on the Members tab, and on the Recruiting tab's Applications view.
local RETURN_DAYS = 14
local RETURN_ICON = "|t18:18:EsoUI/Art/DailyLoginRewards/Keyboard/returningplayerrewards_up.dds|t"
local RETURN_COLOR = "D4AF37"

local function FormatDay(ts)
    return ts and os.date("%Y-%m-%d", ts) or "?"
end

local function RankIdOf(guildId, rankIndex)
    if not rankIndex then return nil end
    return GetGuildRankId(guildId, rankIndex)
end

-- The rank index today of a saved old rank (nil when that rank is gone).
function Members:OldRankIndex(guildId, rec)
    if not rec then return nil end
    if rec.rankId then
        local index = GetGuildRankIndex(guildId, rec.rankId)
        if index and index > 0 and index <= GetNumGuildRanks(guildId) then return index end
    end
    if rec.rank and rec.rank ~= "" then
        local wanted = zo_strlower(rec.rank)
        for i = 1, GetNumGuildRanks(guildId) do
            if zo_strlower(GetFinalGuildRankName(guildId, i)) == wanted then return i end
        end
    end
    return nil
end

-- The old rank's name as the guild calls it today (or as it was called, when it is gone).
function Members:OldRankName(guildId, rec)
    local index = self:OldRankIndex(guildId, rec)
    if index then return GetFinalGuildRankName(guildId, index) end
    return rec and rec.rank or "?"
end

function Members:GetRemoved(guildId, name)
    local list = self.sv.removed[guildId]
    local rec = list and list[name]
    if rec and not rec.forgot then return rec end
    return nil
end

-- 2026.12.21.08: Forget old rank (or a rank set after they came back) keeps a small note of the
-- departure that was forgotten. The History tab log is read again at every load, and without the
-- note that departure came back after /reloadui. A later departure is remembered as usual.
function Members:ForgetRemoved(guildId, name)
    local list = self.sv.removed[guildId]
    local rec = list and list[name]
    if rec and not rec.forgot then list[name] = { forgot = GetTimeStamp() } end
end

-- A live removal (event or login check): the rank they had in the roster. The history event that
-- follows fills in the exact time and who kicked them.
-- after: they left after this time (the login check only knows "since the last snapshot").
function Members:RememberLive(guildId, name, after)
    if not name or name == "" or name == GetDisplayName() then return end
    local snap = self.sv.lastRank[guildId]
    local rankId = snap and snap[name]
    if snap then snap[name] = nil end
    if not rankId then return end
    local index = GetGuildRankIndex(guildId, rankId)
    self.sv.removed[guildId] = self.sv.removed[guildId] or {}
    self.sv.removed[guildId][name] = {
        rankId = rankId,
        rank = (index and index > 0) and GetFinalGuildRankName(guildId, index) or nil,
        left = GetTimeStamp(),
        after = after or (GetTimeStamp() - 60),
    }
end

-- From roster history: a leave or kick that is their newest roster event. rankName/rankId: their
-- newest rank in the history we have (join, promotion or demotion), if any.
function Members:RememberFromHistory(guildId, name, ts, kickedBy, rankName, rankId)
    if not name or name == "" or name == GetDisplayName() then return end
    self.sv.removed[guildId] = self.sv.removed[guildId] or {}
    local list = self.sv.removed[guildId]
    local rec = list[name]
    if rec and rec.forgot then
        if ts <= rec.forgot then return end   -- the departure you forgot (or an older one)
        rec = nil
    end
    if rec and rec.histLeft and rec.histLeft >= ts then return end   -- an older departure
    if rec and not rec.histLeft and ts < (rec.after or rec.left or 0) then
        -- A live record of a newer departure, and this history event is an older one: keep it.
        return
    end
    if not rec then
        if not rankName and not rankId then return end   -- nothing to give back
        rec = {}
        list[name] = rec
    end
    rec.left, rec.histLeft, rec.after = ts, ts, nil
    rec.by = kickedBy
    if not rec.rankId and not rec.rank then rec.rankId, rec.rank = rankId, rankName end
end

-- They are back in the guild (live join, login check, or a join in roster history after they left).
function Members:NoteRejoin(guildId, name, ts)
    local rec = self:GetRemoved(guildId, name)
    if rec and ts and ts > (rec.left or 0) and ts > (rec.back or 0) then rec.back = ts end
end

-- The saved old rank of someone who rejoined in the last RETURN_DAYS days, else nil.
function Members:Returning(guildId, name)
    local rec = self:GetRemoved(guildId, name)
    if rec and rec.back and GetTimeStamp() - rec.back < RETURN_DAYS * 86400 then return rec end
    return nil
end

-- A name with the returning mark (gold, with the game's returning player icon), or the name as is.
function Members:ReturningName(guildId, name, text)
    if not self:Returning(guildId, name) then return text or name end
    return RETURN_ICON .. " |c" .. RETURN_COLOR .. (text or name) .. "|r"
end

-- Applications rows: someone with a saved old rank who is not in that guild now (applying or
-- invited), or who rejoined in the last RETURN_DAYS days.
function Members:FormerName(guildId, name, text)
    local rec = self:GetRemoved(guildId, name)
    if not rec or (U.IsMember(guildId, name) and not self:Returning(guildId, name)) then return text or name end
    return RETURN_ICON .. " |c" .. RETURN_COLOR .. (text or name) .. "|r"
end

-- Tooltip line for anyone with a saved old rank: "Returning member. Rank before they left: ..."
function Members:ReturningLine(guildId, name)
    local rec = self:GetRemoved(guildId, name)
    if not rec then return nil end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_RETURNING_MEMBER_RANK_BEFORE_THEY_LEFT), self:OldRankName(guildId, rec), FormatDay(rec.left))
end

-- Members tab rows and the at-login check read the roster; this keeps the saved ranks current.
function Members:SnapshotRanks(guildId)
    local snap = {}
    for i = 1, GetNumGuildMembers(guildId) do
        local name, _, rankIndex = GetGuildMemberInfo(guildId, i)
        snap[name] = RankIdOf(guildId, rankIndex)
    end
    self.sv.lastRank[guildId] = snap
    self.sv.lastRankAt[guildId] = GetTimeStamp()
end

-- At login: who left while you were away (in the saved ranks, not in the roster now) and who came
-- back (in the roster now, not in the saved ranks, with an old rank kept).
function Members:CheckRemovedAtLogin()
    for _, guildId in ipairs(U.GetGuildIds()) do
        local count = GetNumGuildMembers(guildId)
        local snap = self.sv.lastRank[guildId]
        if count > 0 then
            local ok = true
            if snap then
                local gone, saved = {}, 0
                for name in pairs(snap) do
                    saved = saved + 1
                    if not U.IsMember(guildId, name) then gone[#gone + 1] = name end
                end
                -- A half-loaded roster must not look like a mass kick.
                ok = not (#gone > 10 and #gone > saved / 2)
                if ok then
                    for _, name in ipairs(gone) do self:RememberLive(guildId, name, self.sv.lastRankAt[guildId]) end
                    local back = {}
                    for i = 1, count do
                        local name = GetGuildMemberInfo(guildId, i)
                        if snap[name] == nil and self:GetRemoved(guildId, name) then
                            self:NoteRejoin(guildId, name, GetTimeStamp())
                            back[#back + 1] = name
                        end
                    end
                    self:TellReturning(guildId, back)
                end
            end
            if ok then self:SnapshotRanks(guildId) end
        end
    end
    -- Guilds you are no longer in: their saved ranks go (the removed list stays, in case you rejoin).
    for guildId in pairs(self.sv.lastRank) do
        if not U.IsPlayerInGuild(guildId) then self.sv.lastRank[guildId], self.sv.lastRankAt[guildId] = nil, nil end
    end
end

-- "@name is back in Guild. Their rank before they left: Officer (left 2026-11-03)."
-- 2026.12.20.04: on screen (and in the chat and Command Center's inbox), for every returning
-- member; the "give it back" hint only when the old rank is above the one they have now and
-- you may promote in that guild.
function Members:TellReturning(guildId, names)
    if not self.sv.returnAlert or #names == 0 then return end
    for _, name in ipairs(names) do
        local rec = self:GetRemoved(guildId, name)
        local old = self:OldRankIndex(guildId, rec)
        local now = U.GetMemberRank(guildId, name)
        local mine = U.GetMemberRank(guildId, GetDisplayName())
        local canRestore = old and now and mine and old < now and old > mine and U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE)
        U.Alert(string.format(GetString(canRestore and SI_FURYSGUILDTOOLSET_IS_BACK_IN_RANK_BEFORE_THEY_LEFT or SI_FURYSGUILDTOOLSET_IS_BACK_IN_RANK_BEFORE_THEY_LEFT_2),
            name, U.GuildName(guildId), self:OldRankName(guildId, rec), FormatDay(rec.left)), { tab = "members", level = "warn" }, "returned")
    end
end

function Members:RegisterRemovedEvents()
    local NS = "FurysGuildToolset_Removed"
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_GUILD_MEMBER_REMOVED, function(_, guildId, name)
        self:RememberLive(guildId, name)
    end)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_GUILD_MEMBER_ADDED, function(_, guildId, name)
        local snap = self.sv.lastRank[guildId]
        if snap then snap[name] = RankIdOf(guildId, U.GetMemberRank(guildId, name)) end
        if self:GetRemoved(guildId, name) then
            self:NoteRejoin(guildId, name, GetTimeStamp())
            self:TellReturning(guildId, { name })
            GT.Report:RefreshIfShown()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(NS, EVENT_GUILD_MEMBER_RANK_CHANGED, function(_, guildId, name, rankIndex)
        local snap = self.sv.lastRank[guildId]
        if snap then snap[name] = RankIdOf(guildId, rankIndex) end
        -- Back in the guild and someone set their rank (Give back old rank, or by hand): done.
        if U.IsMember(guildId, name) then self:ForgetRemoved(guildId, name) end
    end)
end

-- Right-click on a member who has an old rank above the one they have now.
function Members:OldRankItem(m)
    local rec = self:GetRemoved(m.guildId, m.name)
    local old = self:OldRankIndex(m.guildId, rec)
    -- only a rank below your own can be given, and only with the promote permission
    local mine = U.GetMemberRank(m.guildId, GetDisplayName())
    if not old or not mine or not m.rankIndex or old >= m.rankIndex or old <= mine
        or not U.HasPermission(m.guildId, GUILD_PERMISSION_PROMOTE) then return nil end
    local rankName = GetFinalGuildRankName(m.guildId, old)
    return { label = string.format(GetString(SI_FURYSGUILDTOOLSET_GIVE_BACK_OLD_RANK_ASKS_FIRST), rankName),
        tip = string.format(GetString(SI_FURYSGUILDTOOLSET_THEIR_RANK_BEFORE_THEY_LEFT_ON), rankName, FormatDay(rec.left)),
        fn = function() A.SetRank(m.guildId, m.name, old, function() GT.Report:RefreshIfShown() end) end }
end

-- Show: Removed. People who left or were kicked from the shown guilds, with their old rank,
-- not counting anyone who is back in that guild.
-- allGuilds (Recruiting tab): every guild you are in, no rank filter.
function Members:GetRemovedList(searchText, allGuilds)
    local list = {}
    local search = zo_strlower(searchText or "")
    for _, guildId in ipairs(U.GetGuildIds()) do
        if allGuilds or self:GuildShown(guildId) then
            for name, rec in pairs(self.sv.removed[guildId] or {}) do
                if not rec.forgot and not U.IsMember(guildId, name) then
                    local m = { guildId = guildId, name = name, rec = rec, rankIndex = self:OldRankIndex(guildId, rec) or 99,
                        rankName = self:OldRankName(guildId, rec) }
                    if (allGuilds or self:RankMatches(self.sv.filter, m)) and (search == "" or zo_strlower(name):find(search, 1, true)
                        or zo_strlower(m.rankName):find(search, 1, true) or zo_strlower(rec.by or ""):find(search, 1, true)) then
                        list[#list + 1] = m
                    end
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if (a.rec.left or 0) ~= (b.rec.left or 0) then return (a.rec.left or 0) > (b.rec.left or 0) end
        return zo_strlower(a.name) < zo_strlower(b.name)
    end)
    return list
end

local function HowTheyLeft(rec)
    if rec.by and rec.by ~= "" then return string.format(GetString(SI_FURYSGUILDTOOLSET_KICKED_BY), rec.by) end
    if rec.histLeft then return GetString(SI_FURYSGUILDTOOLSET_LEFT_ON_THEIR_OWN) end
    return ""
end

-- The Removed list's own columns (Members tab Show: Removed, Recruiting tab View: Removed). No
-- sort keys: the window sorts every column by what it says (dates as dates).
function Members:RemovedColumns(showGuild)
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 190 },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK_BEFORE_THEY_LEFT), width = 190 },
        { title = GetString(SI_FURYSGUILDTOOLSET_LEFT_2), width = 110 },
        { title = GetString(SI_FURYSGUILDTOOLSET_HOW_THEY_LEFT), width = 220 },
    }
    if showGuild then columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 160 } end
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = "", width = math.max(40, 1140 - used) }
    return columns
end

function Members:RemovedRows(searchText, allGuilds, showGuild)
    local rows = {}
    for _, m in ipairs(self:GetRemovedList(searchText, allGuilds)) do
        local rec = m.rec
        local rankCell = m.rankIndex ~= 99 and ("|c" .. self:GetRankColor(m.rankIndex) .. m.rankName .. "|r")
            or ("|c" .. GT.Theme.HEX.MUTED .. m.rankName .. "|r")
        local cells = { m.name, rankCell, FormatDay(rec.left), HowTheyLeft(rec) }
        if showGuild then cells[#cells + 1] = "|c" .. GT.Theme.HEX.SUB .. U.GuildName(m.guildId) .. "|r" end
        cells[#cells + 1] = ""
        local row = { cells = cells, faded = true,
            tooltip = table.concat({ m.name .. " - " .. U.GuildName(m.guildId),
                string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_BEFORE_THEY_LEFT_TEXT), m.rankName, FormatDay(rec.left)),
                HowTheyLeft(rec) }, "\n") }
        local items = {}
        for _, item in ipairs(GT.Report.ContactItems(m.name, { guildId = m.guildId, noRemove = true })) do items[#items + 1] = item end
        items[#items + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_FORGET_OLD_RANK), divider = true,
            tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_OFF_THE_REMOVED_LIST), m.name),
            fn = function()
                self:ForgetRemoved(m.guildId, m.name)
                GT.Report:RefreshIfShown()
            end }
        rows[#rows + 1] = GT.Report.AddMenu(row, items)
    end
    return rows
end

function Members:RemovedExportLines(searchText, allGuilds)
    local lines = { "Guild\tMember\tRank before they left\tLeft\tKicked by" }
    for _, m in ipairs(self:GetRemovedList(searchText, allGuilds)) do
        lines[#lines + 1] = table.concat({ U.GuildName(m.guildId), m.name, m.rankName, FormatDay(m.rec.left), m.rec.by or "" }, "\t")
    end
    return lines
end
