-- Hopper Watch: reports people who join a guild and leave again within X hours (usually
-- looking for an open bank), lets you blacklist them, and keeps an account-wide watchlist
-- that warns you when a known hopper joins any of your other guilds.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local HopperWatch = GT:RegisterModule("hoppers", {})
HopperWatch.rebuildsFromLog = true   -- Rescan rebuilds it from the History log (see History:PrepareBackfill)

local KEEP_JOINS_SECONDS = 30 * 86400
local KEEP_RECORDS_SECONDS = 60 * 86400

HopperWatch.defaults = {
    enabled = false,   -- every feature starts turned off on a new install (Albert, 1.3.0)
    maxHours = 48,
    countKicks = false,
    autoWatchlist = false,
    alertOnWatchlistJoin = false,
    openWindowOnLogin = false,
    blacklistNote = "Bank hopper: joined and left within <<1>>",
    joins = {},        -- [guildId][displayName] = join timestamp
    records = {},      -- list of { id, guildId, guildName, name, joinTs, leaveTs, kicked, status }
    watchlist = {},    -- [lowercase displayName] = { name, reason, ts }
}

-- Settings each guild has its own copy of (see GT:GuildSettings).
HopperWatch.guildKeys = { "maxHours", "countKicks", "autoWatchlist", "alertOnWatchlistJoin", "blacklistNote" }

-- 2026.12.09.04: an officer kicking someone and inviting them back within this time (fixing a
-- rank, for example) is not a new member, so leaving soon after doesn't make them a hopper.
local REJOIN_S = 10 * 60
-- 2026.12.09.04: hoppers found when the log is worked out again (gap check, Rescan) that left
-- longer ago than this come in dismissed and are not added to the watchlist.
local OLD_FIND_S = 7 * 86400

function HopperWatch:G(guildId)
    return GT:GuildSettings(self, guildId)
end

function HopperWatch:Initialize(sv)
    self.sv = sv
    sv.autoBlacklist = nil -- v0.2.3: removed, report only
    self.sessionStart = GetTimeStamp()
    self.returnedWhileAway = {}
    sv.rejoins = sv.rejoins or {}
    self:UndoOldWatchlistAdds()
    self:Prune()
    self:RegisterTabs()

    self:UpdateEventRegistration()
end

function HopperWatch:OnPlayerActivated()
    -- 2026.12.09.04, once: the gap check in 2026.12.09.01-.03 rebuilt the hopper report and every
    -- record came back "open". One on the guild's blacklist is blacklisted again; one found from
    -- weeks-old history (made more than 7 days after the leave) is dismissed.
    if self.sv.hopperFix ~= 1 then
        self.sv.hopperFix = 1
        for _, record in ipairs(self.sv.records) do
            if record.status == "open" and record.createdAt and record.leaveTs then
                if U.IsPlayerInGuild(record.guildId) and self:IsOnGuildBlacklist(record.guildId, record.name) then
                    record.status = "blacklisted"
                elseif record.createdAt - record.leaveTs > OLD_FIND_S then
                    record.status = "dismissed"
                end
            end
        end
    end
    if self.watchFixNote then
        U.Print("%s", self.watchFixNote)
        self.watchFixNote = nil
    end
end

-- The watchlist join alert only listens while the hopper report is turned on.
function HopperWatch:UpdateEventRegistration()
    if self.sv.enabled then
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Hopper", EVENT_GUILD_MEMBER_ADDED, function(_, guildId, displayName)
            self:OnMemberAdded(guildId, displayName)
        end)
    else
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_Hopper", EVENT_GUILD_MEMBER_ADDED)
    end
end

function HopperWatch:GetHistoryCategories()
    if not self.sv.enabled then return {} end
    return { GUILD_HISTORY_EVENT_CATEGORY_ROSTER }
end

function HopperWatch:Prune()
    local now = GetTimeStamp()
    local maxHours = GT:MaxGuildSetting(self, "maxHours")
    for _, members in pairs(self.sv.joins) do
        for name, ts in pairs(members) do
            -- A join only matters until the "leave within" limit has passed.
            if now - ts > math.min(KEEP_JOINS_SECONDS, maxHours * 3600 + 86400) then members[name] = nil end
        end
    end
    for i = #self.sv.records, 1, -1 do
        if now - self.sv.records[i].leaveTs > KEEP_RECORDS_SECONDS then table.remove(self.sv.records, i) end
    end
end

-- Watchlist ------------------------------------------------------------------

function HopperWatch:GetWatch(name)
    return self.sv.watchlist[zo_strlower(name)]
end

function HopperWatch:AddWatch(name, reason)
    self.sv.watchlist[zo_strlower(name)] = { name = name, reason = reason, ts = GetTimeStamp() }
    GT.Report:RefreshIfShown()
end

function HopperWatch:RemoveWatch(name)
    self.sv.watchlist[zo_strlower(name)] = nil
    GT.Report:RefreshIfShown()
end

function HopperWatch:OnMemberAdded(guildId, displayName)
    if not GT:IsAlertGuild(guildId) or not self:G(guildId).alertOnWatchlistJoin then return end
    local watch = self:GetWatch(displayName)
    if watch then
        U.Alert(zo_strformat("Watchlist: <<1>> just joined <<2>>. Note: <<3>>", displayName, U.GuildName(guildId), watch.reason), { tab = "watchlist", level = "bad" })
        return
    end
    -- 1.34.25 (Albert): people on another of your guilds' blacklists count as watched too.
    local bans = self:GetBlacklistedIn(displayName, guildId)
    if #bans > 0 then
        U.Alert(zo_strformat("Watchlist: <<1>> just joined <<2>>. On the <<3>> blacklist: <<4>>", displayName, U.GuildName(guildId),
            U.GuildName(bans[1].guildId), bans[1].note ~= "" and bans[1].note or "no note"), { tab = "watchlist", level = "bad" })
    end
end

-- Everyone on the blacklists of your guilds (1.34.25, Albert: the Blacklist tab lists them
-- with their notes). [lowercase name] = { name, bans = { { guildId, note }, ... } }.
-- Read once per redraw of the window. Guilds whose blacklist you can't see add nobody.
function HopperWatch:GetBlacklists()
    return GT.Report:Cached("hoppers:blacklists", function()
        local people = {}
        for _, guildId in ipairs(U.GetGuildIds()) do
            for i = 1, GetNumGuildBlacklistEntries(guildId) do
                local accountName, note = GetGuildBlacklistInfoAt(guildId, i)
                if accountName and accountName ~= "" then
                    local key = zo_strlower(accountName)
                    local person = people[key]
                    if not person then
                        person = { name = accountName, bans = {} }
                        people[key] = person
                    end
                    person.bans[#person.bans + 1] = { guildId = guildId, note = note or "" }
                end
            end
        end
        return people
    end)
end

-- The blacklists they are on, leaving out exceptGuildId.
function HopperWatch:GetBlacklistedIn(name, exceptGuildId)
    local list = {}
    local person = self:GetBlacklists()[zo_strlower(name)]
    if person then
        for _, ban in ipairs(person.bans) do
            if ban.guildId ~= exceptGuildId then list[#list + 1] = ban end
        end
    end
    return list
end

-- History -------------------------------------------------------------------

local function RejoinKey(guildId, name)
    return tostring(guildId) .. ":" .. zo_strlower(name)
end

function HopperWatch:RecordJoin(guildId, name, ts, isLive)
    local joins = self.sv.joins
    joins[guildId] = joins[guildId] or {}
    if (joins[guildId][name] or 0) < ts then joins[guildId][name] = ts end
    local key = RejoinKey(guildId, name)
    local kickedAt = self.kickedAt and self.kickedAt[key]
    if kickedAt and ts >= kickedAt and ts - kickedAt <= REJOIN_S then self.sv.rejoins[key] = ts end
    -- Live joins are announced by EVENT_GUILD_MEMBER_ADDED; collect the ones we missed while offline.
    if not isLive and not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_ROSTER, guildId) and (self:GetWatch(name) or #self:GetBlacklistedIn(name, guildId) > 0) then
        self.returnedWhileAway[#self.returnedWhileAway + 1] = { guildId = guildId, name = name }
    end
end

function HopperWatch:RecordLeave(guildId, name, ts, eventId, kicked)
    local joins = self.sv.joins[guildId]
    local joinTs = joins and joins[name]
    if joins then joins[name] = nil end
    local key = RejoinKey(guildId, name)
    if kicked then
        self.kickedAt = self.kickedAt or {}
        self.kickedAt[key] = ts
    end
    local rejoined = self.sv.rejoins[key]
    self.sv.rejoins[key] = nil
    if not joinTs or ts < joinTs then return end
    if rejoined and rejoined == joinTs then return end   -- kicked and invited back by an officer
    local g = self:G(guildId)
    if kicked and not g.countKicks then return end
    if ts - joinTs > g.maxHours * 3600 then return end

    local id = tostring(guildId) .. ":" .. tostring(eventId)
    for _, record in ipairs(self.sv.records) do
        if record.id == id then return end
    end
    local oldFind = self.rebuilding and GetTimeStamp() - ts > OLD_FIND_S
    local record = {
        id = id, guildId = guildId, guildName = U.GuildName(guildId), name = name,
        joinTs = joinTs, leaveTs = ts, kicked = kicked, status = oldFind and "dismissed" or "open", createdAt = GetTimeStamp(),
    }
    table.insert(self.sv.records, record)

    local stay = U.FormatDuration(ts - joinTs)
    local live = GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_ROSTER, guildId) and not self.rebuilding
    if live then
        U.Alert(zo_strformat("Hopper: <<1>> left <<2>> <<3>> after joining.", name, record.guildName, stay), { tab = "hoppers", level = "warn" })
    end
    if g.autoWatchlist and not oldFind and not self:GetWatch(name) then
        local reason = zo_strformat("left <<1>> after <<2>> (<<3>>)", record.guildName, stay, os.date("%Y-%m-%d", ts))
        self:AddWatch(name, reason)
        GT.AutoLog:RecordWatchlist(guildId, name, zo_strformat("joined <<1>>, left <<2>> later on <<3>> (limit <<4>>h)",
            U.FormatDate(joinTs), stay, U.FormatDate(ts), g.maxHours), live)
    end
    GT.Report:RefreshIfShown()
end

function HopperWatch:OnHistoryEvent(guildId, category, info, isLive)
    if not self.sv.enabled or not GT:IsAlertGuild(guildId) then return end
    local t = info.eventType
    if t == GUILD_HISTORY_ROSTER_EVENT_JOIN then
        self:RecordJoin(guildId, info.actingDisplayName, info.timestampS, isLive)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_APPLICATION_ACCEPTED then
        self:RecordJoin(guildId, info.targetDisplayName, info.timestampS, isLive)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_LEAVE then
        self:RecordLeave(guildId, info.actingDisplayName, info.timestampS, info.eventId, false)
    elseif t == GUILD_HISTORY_ROSTER_EVENT_KICKED then
        self:RecordLeave(guildId, info.targetDisplayName, info.timestampS, info.eventId, true)
    end
end

function HopperWatch:OnHistoryCaughtUp()
    local fresh = 0
    for _, record in ipairs(self.sv.records) do
        if record.status == "open" and record.createdAt >= self.sessionStart and GT:IsAlertGuild(record.guildId) then fresh = fresh + 1 end
    end
    if fresh > 0 then
        U.Alert(zo_strformat("<<1>> <<1[person/people]>> joined and left again quickly since your last login. /gt hoppers", fresh), { tab = "hoppers", level = "warn" })
        if self.sv.openWindowOnLogin and FurysGuildToolset_Report:IsHidden() then GT.Report:Show("hoppers") end
    end
    for _, seen in ipairs(self.returnedWhileAway) do
        if U.IsMember(seen.guildId, seen.name) and GT:IsAlertGuild(seen.guildId) then
            U.Alert(zo_strformat("Watchlist: <<1>> joined <<2>> while you were offline.", seen.name, U.GuildName(seen.guildId)), { tab = "watchlist", level = "bad" })
        end
    end
    self.returnedWhileAway = {}
end

-- Recomputes the hopper report from the History log (used by /gt reset).
function HopperWatch:RebuildFromLog(entries)
    local list = {}
    for _, e in ipairs(entries) do
        if e.t == "join" or e.t == "app_ok" or e.t == "leave" or e.t == "kick" then list[#list + 1] = e end
    end
    table.sort(list, function(a, b) if a.ts ~= b.ts then return a.ts < b.ts end return a.id < b.id end)
    local oldRecords = {}
    for _, record in ipairs(self.sv.records) do oldRecords[record.id] = record end
    self.sv.records, self.sv.joins, self.sv.rejoins, self.kickedAt = {}, {}, {}, {}
    self.rebuilding = true
    for _, e in ipairs(list) do
        if self.sv.enabled and GT:IsAlertGuild(e.g) then
            if e.t == "join" then self:RecordJoin(e.g, e.who, e.ts, true)
            elseif e.t == "app_ok" then self:RecordJoin(e.g, e.target, e.ts, true)
            elseif e.t == "leave" then self:RecordLeave(e.g, e.who, e.ts, e.id, false)
            elseif e.t == "kick" then self:RecordLeave(e.g, e.target, e.ts, e.id, true) end
        end
    end
    self.rebuilding = false
    -- 2026.12.09.04: what you already did with a hopper (blacklisted, dismissed) is kept.
    for _, record in ipairs(self.sv.records) do
        local old = oldRecords[record.id]
        if old then record.status, record.createdAt = old.status, old.createdAt end
    end
    return self:CountOpen()
end

-- 2026.12.09.04, once: the gap check in 2026.12.09.01-.03 worked the hoppers out again from
-- months of history and added everyone who had ever left quickly to the watchlist (and the Auto
-- tab) with today's date. An automatic entry whose leave date is more than two days before the
-- day it was added came from that, not from a live leave, so it is taken off again.
local AUTO_REASON = "^left .- after .- %((%d%d%d%d%-%d%d%-%d%d)%)$"
local AUTOLOG_REASON = "left .- later on (%d%d%d%d%-%d%d%-%d%d)"

function HopperWatch:UndoOldWatchlistAdds()
    local sv = self.sv
    if sv.watchFix then return end
    sv.watchFix = 1
    local function Stale(leftDate, addedTs)
        return leftDate ~= nil and addedTs ~= nil and leftDate < os.date("%Y-%m-%d", addedTs - 2 * 86400)
    end
    local removed = 0
    for key, entry in pairs(sv.watchlist) do
        if Stale((entry.reason or ""):match(AUTO_REASON), entry.ts) then
            sv.watchlist[key] = nil
            removed = removed + 1
        end
    end
    local autoLog = GT.sv.modules.auto
    if autoLog and autoLog.entries then
        for i = #autoLog.entries, 1, -1 do
            local e = autoLog.entries[i]
            if e.kind == "watchlist" and Stale((e.reason or ""):match(AUTOLOG_REASON), e.ts) then table.remove(autoLog.entries, i) end
        end
    end
    if removed > 0 then
        self.watchFixNote = string.format("Watchlist: removed %d %s the History gap check had added from old history.", removed,
            removed == 1 and "person" or "people")
    end
end

-- Blacklist helpers ----------------------------------------------------------

function HopperWatch:BlacklistNote(record)
    return zo_strformat(self:G(record.guildId).blacklistNote, U.FormatDuration(record.leaveTs - record.joinTs))
end

-- 1.27.0: the guild's blacklist is read once per redraw of the window, not once per row.
function HopperWatch:IsOnGuildBlacklist(guildId, name)
    local set = GT.Report:Cached("hoppers:blacklist:" .. guildId, function()
        local names = {}
        for i = 1, GetNumGuildBlacklistEntries(guildId) do
            local accountName = GetGuildBlacklistInfoAt(guildId, i)
            if accountName then names[zo_strlower(accountName)] = true end
        end
        return names
    end)
    return set[zo_strlower(name)] == true
end

function HopperWatch:MarkBlacklisted(record)
    record.status = "blacklisted"
    GT.Report:RefreshIfShown()
end

-- Used by "Blacklist all new" (confirmed once for the whole list). Mails each person
-- the reason when that guild's blacklist mail is on.
function HopperWatch:BlacklistRecord(record)
    if A.BlacklistAndMail(record.guildId, record.name, self:BlacklistNote(record)) then self:MarkBlacklisted(record) end
end

-- Report tabs ---------------------------------------------------------------

function HopperWatch:CountOpen()
    local n = 0
    for _, record in ipairs(self.sv.records) do
        if record.status == "open" and GT:IsAlertGuild(record.guildId) then n = n + 1 end
    end
    return n
end

function HopperWatch:GetRecordRow(record)
    local stay = U.FormatDuration(record.leaveTs - record.joinTs)
    local inGuild = U.IsPlayerInGuild(record.guildId)
    if record.status == "open" and inGuild and self:IsOnGuildBlacklist(record.guildId, record.name) then
        record.status = "blacklisted"
    end
    -- 1.34.61 (Albert: the tabs should feel like Members): one row of columns.
    local state = record.status == "blacklisted" and "|c5EE6A0blacklisted|r"
        or record.status == "dismissed" and "|c8A86B0dismissed|r" or "|cECEAF8open|r"
    if self:GetWatch(record.name) then state = state .. ", on your watchlist" end
    local cells = { record.name, record.kicked and "was kicked" or "left", record.guildName, stay,
        U.FormatAgo(record.leaveTs), state }

    local actions = {}
    if record.status ~= "blacklisted" and inGuild then
        actions[#actions + 1] = { label = "Kick and blacklist (asks first)", tip = "Kicks them if they are back in that guild, and adds them to its blacklist. Asks first, and can mail them the reason.", fn = function()
            local mark = function() self:MarkBlacklisted(record) end
            if U.IsMember(record.guildId, record.name) then
                A.Kick(record.guildId, record.name, true, self:BlacklistNote(record), mark)
            else
                A.ConfirmBlacklist(record.guildId, record.name, self:BlacklistNote(record), mark)
            end
        end }
    end
    if self:GetWatch(record.name) then
        actions[#actions + 1] = { label = "Unwatch", tip = "Takes them off your watchlist.", fn = function() self:RemoveWatch(record.name) end }
    else
        actions[#actions + 1] = { label = "Watch", tip = "Adds them to your watchlist, so you get an alert if they join any of your guilds.", fn = function()
            self:AddWatch(record.name, zo_strformat("left <<1>> after <<2>>", record.guildName, stay))
        end }
    end
    if record.status == "open" then
        actions[#actions + 1] = { label = "Dismiss", tip = "Hides this entry.", fn = function()
            record.status = "dismissed"
            GT.Report:RefreshIfShown()
        end }
    end
    for _, item in ipairs(GT.Report.ContactItems(record.name, { noRemove = true, guildId = record.guildId })) do actions[#actions + 1] = item end
    return GT.Report.AddMenu({
        cells = cells,
        sortKeys = { [4] = record.leaveTs - record.joinTs, [5] = -record.leaveTs },
        tooltip = string.format("%s\nJoined %s\nLeft %s", record.name, U.FormatDate(record.joinTs), U.FormatDate(record.leaveTs)),
    }, actions)
end

function HopperWatch:GetVisibleRecords()
    local list = {}
    for _, record in ipairs(self.sv.records) do
        if GT:IsAlertGuild(record.guildId) then list[#list + 1] = record end
    end
    table.sort(list, function(a, b) return a.leaveTs > b.leaveTs end)
    return list
end

function HopperWatch:GetSortedWatchlist()
    local list = {}
    for _, entry in pairs(self.sv.watchlist) do list[#list + 1] = entry end
    table.sort(list, function(a, b) return a.ts > b.ts end)
    return list
end

-- 1.34.61: the columns, the same look as the Members tab (click a heading to sort).
function HopperWatch:HoppersTabColumns()
    local columns = {
        { title = "Member", width = 200 },
        { title = "What", width = 110, tip = "Left the guild, or was kicked." },
        { title = "Guild", width = 180 },
        { title = "Stayed", width = 80, tip = "How long they were in the guild." },
        { title = "When", width = 110, tip = "How long ago they left." },
    }
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = "State", width = math.max(120, 1140 - used), tip = "Open, blacklisted or dismissed, and whether they are on your watchlist." }
    return columns
end

function HopperWatch:HoppersTabRows()
    local rows = {}
    for _, record in ipairs(self:GetVisibleRecords()) do rows[#rows + 1] = self:GetRecordRow(record) end
    return rows
end

function HopperWatch:HoppersTabExportLines()
    local lines = { "Guild\tMember\tJoined\tLeft\tHours in guild\tHow\tStatus" }
    for _, r in ipairs(self:GetVisibleRecords()) do
        lines[#lines + 1] = table.concat({ r.guildName, r.name, U.FormatDate(r.joinTs), U.FormatDate(r.leaveTs),
            string.format("%.1f", (r.leaveTs - r.joinTs) / 3600), r.kicked and "kicked" or "left", r.status }, "\t")
    end
    return lines
end

-- The Blacklist tab (1.34.25, was Watchlist): your own watchlist plus everyone on your guilds' blacklists,
-- one row per person. entry = { name, watch = watchlist entry or nil, bans = { { guildId, note } } }
function HopperWatch:GetWatchEntries()
    return GT.Report:Cached("hoppers:watchentries", function()
        local byKey = {}
        local list = {}
        for key, watch in pairs(self.sv.watchlist) do
            local entry = { name = watch.name, watch = watch, bans = {} }
            byKey[key] = entry
            list[#list + 1] = entry
        end
        for key, person in pairs(self:GetBlacklists()) do
            local entry = byKey[key]
            if not entry then
                entry = { name = person.name, bans = {} }
                byKey[key] = entry
                list[#list + 1] = entry
            end
            entry.bans = person.bans
        end
        local sort = self.watchSort or { key = "added", desc = true }
        local function Value(e)
            if sort.key == "name" then return zo_strlower(e.name)
            elseif sort.key == "why" then return zo_strlower(e.watch and e.watch.reason or "")
            elseif sort.key == "blacklist" then return zo_strlower(self:BanText(e, true))
            end
            return e.watch and e.watch.ts or 0
        end
        table.sort(list, function(x, y)
            local a, b = Value(x), Value(y)
            if a ~= b then
                if sort.desc then return a > b end
                return a < b
            end
            return zo_strlower(x.name) < zo_strlower(y.name)
        end)
        return list
    end)
end

-- "nUber: hopper, took 40 stacks; Alpha: spam". plain = without colors.
function HopperWatch:BanText(entry, plain)
    local parts = {}
    for _, ban in ipairs(entry.bans) do
        local guild = U.GuildName(ban.guildId)
        local note = ban.note ~= "" and ban.note or "no note"
        parts[#parts + 1] = plain and (guild .. ": " .. note) or ("|cFF6B86" .. guild .. ":|r " .. note)
    end
    return table.concat(parts, plain and "; " or "  ")
end

function HopperWatch:WatchlistTabExportLines()
    local lines = { "Member\tWatchlist reason\tAdded to watchlist\tBlacklisted in\tBlacklist notes" }
    for _, e in ipairs(self:GetWatchEntries()) do
        local guilds = {}
        for _, ban in ipairs(e.bans) do guilds[#guilds + 1] = U.GuildName(ban.guildId) end
        lines[#lines + 1] = table.concat({ e.name, ((e.watch and e.watch.reason or ""):gsub("[\t\n]", " ")),
            e.watch and U.FormatDate(e.watch.ts) or "", table.concat(guilds, ", "), (self:BanText(e, true):gsub("[\t\n]", " ")) }, "\t")
    end
    return lines
end

HopperWatch.watchColumns = {
    { title = "Member", width = 180, sort = "name" },
    { title = "Watchlist reason", width = 220, sort = "why", tip = "Why you put them on your watchlist. Empty: they are only on a guild blacklist." },
    { title = "Blacklist notes", width = 380, sort = "blacklist", tip = "The guilds whose blacklist they are on, each with its blacklist note. Read from the game's own guild blacklists; a guild only shows if you are allowed to see its blacklist." },
    { title = "Added", width = 110, sort = "added", tip = "When you put them on your watchlist." },
}

function HopperWatch:WatchlistTabRows()
    local rows = {}
    for _, e in ipairs(self:GetWatchEntries()) do
        local name = e.name
        local actions = {}
        if e.watch then
            actions[#actions + 1] = { label = "Remove from watchlist", tip = "Takes them off your watchlist. They stay on any guild blacklist (and on this tab while they are).", fn = function() self:RemoveWatch(name) end }
        else
            actions[#actions + 1] = { label = "Add to the watchlist", tip = "Adds them to your own watchlist too, with their blacklist note as the reason.", fn = function()
                self:AddWatch(name, self:BanText(e, true))
            end }
        end
        local note = e.watch and ("Watchlist: " .. (e.watch.reason or "")) or nil
        for _, item in ipairs(GT.Report.ContactItems(name, { note = note })) do actions[#actions + 1] = item end
        local tip = {}
        if e.watch then tip[#tip + 1] = "On your watchlist since " .. U.FormatDate(e.watch.ts) .. ": " .. (e.watch.reason or "") end
        for _, ban in ipairs(e.bans) do
            tip[#tip + 1] = string.format("Blacklisted in %s: %s", U.GuildName(ban.guildId), ban.note ~= "" and ban.note or "no note")
        end
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { name, "|cB4B0D8" .. (e.watch and e.watch.reason or "") .. "|r", self:BanText(e), e.watch and U.FormatDate(e.watch.ts) or "" },
            tooltip = table.concat(tip, "\n"),
        }, actions)
    end
    return rows
end

function HopperWatch:HoppersTabSummary()
    local parts = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then parts[#parts + 1] = string.format("%s %dh", U.GuildName(guildId), self:G(guildId).maxHours) end
    end
    if #parts == 0 then return "" end   -- no guild ticked: the tab says so itself
    return string.format("People who left soon after joining, last 60 days. Limit: %s.", table.concat(parts, ", "))
end

function HopperWatch:WatchlistTabSummary()
    local watched, banned = 0, 0
    for _, e in ipairs(self:GetWatchEntries()) do
        if e.watch then watched = watched + 1 end
        if #e.bans > 0 then banned = banned + 1 end
    end
    return string.format("Everyone on your guilds' blacklists (%d), with their notes, plus your own account-wide watchlist (%d). You get an alert when anyone here joins one of your guilds.", banned, watched)
end

function HopperWatch:RegisterTabs()
    GT.Report:RegisterTab({
        id = "hoppers",
            GetOffText = function() return GT:FeatureOffText(self.sv.enabled, "The hopper report", true) end,
        tip = "People who joined and left quickly, often to empty the bank.",
        title = function() return string.format("Bank hoppers (%d)", self:CountOpen()) end,
        about = {
            "Lists people who joined one of your guilds and left again soon after, often to empty the bank.",
            "Right-click one to blacklist them, add them to your watchlist or dismiss them.",
            "How soon counts (48 hours to start) is set for each guild on the Guild rules settings page.",
        },
        emptyText = "No one has joined and left quickly.",
        GetSummary = function() return self:HoppersTabSummary() end,
        columns = function() return self:HoppersTabColumns() end,
        GetRows = function() return self:HoppersTabRows() end,
        GetExportLines = function() return self:HoppersTabExportLines() end,
        footer = {
            { label = "Blacklist all new", tip = "Blacklists everyone new on this list. Asks first.", fn = function()
                local targets = {}
                for _, record in ipairs(self.sv.records) do
                    if record.status == "open" and U.IsPlayerInGuild(record.guildId) then targets[#targets + 1] = record end
                end
                if #targets == 0 then return end
                A.Confirm("Blacklist hoppers", zo_strformat("Add <<1>> <<1[person/people]>> to your guild blacklists?", #targets)
                    .. "\n\nIn guilds where Mail members you blacklist is on, each of them is mailed the reason.", function()
                    for _, record in ipairs(targets) do self:BlacklistRecord(record) end
                end)
            end },
            { label = "Clear dismissed", tip = "Deletes the entries you dismissed.", fn = function()
                for i = #self.sv.records, 1, -1 do
                    if self.sv.records[i].status == "dismissed" then table.remove(self.sv.records, i) end
                end
                GT.Report:RefreshIfShown()
            end },
        },
    })

    GT.Report:RegisterTab({
        id = "watchlist",
        -- 1.34.25 (Albert): called Blacklist now; it lists your guilds' blacklists and your watchlist.
        tip = "Everyone on your guilds' blacklists, with their notes, plus your own watchlist. You get an alert when one joins any of your guilds.",
        title = function() return string.format("Blacklist (%d)", #self:GetWatchEntries()) end,
        about = {
            "Your own list of accounts to keep an eye on, shared by all your guilds, plus everyone on your guilds' blacklists with their blacklist notes.",
            "Add someone from the Bank hoppers tab: right-click them and pick Watch.",
            "To be told when one of them joins, turn on Bank hoppers, then \"Alert when a watchlisted person joins\" for that guild on the Guild rules settings page.",
        },
        emptyText = "Your watchlist and your guilds' blacklists are empty.",
        columns = HopperWatch.watchColumns,
        sortKey = function()
            local sort = self.watchSort or { key = "added", desc = true }
            return sort.key, sort.desc
        end,
        OnSort = function(key)
            local sort = self.watchSort or { key = "added", desc = true }
            if sort.key == key then sort.desc = not sort.desc else sort = { key = key, desc = key == "added" } end
            self.watchSort = sort
            GT.Report:RefreshIfShown()
        end,
        GetSummary = function() return self:WatchlistTabSummary() end,
        GetExportLines = function() return self:WatchlistTabExportLines() end,
        GetRows = function() return self:WatchlistTabRows() end,
    })
end

-- Settings ------------------------------------------------------------------

function HopperWatch:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = "Enable hopper report", getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v; self:UpdateEventRegistration() end, default = defaults.enabled, requiresReload = true },
        { type = "description", text = "How soon a leave counts, kicks, the watchlist and the blacklist note are set for each guild in its own box on the Guild rules page. The watchlist itself is shared by all your guilds." },
        GT.Settings:RulesButton("Opens the Guild rules page, where each guild's hopper settings are set: how soon a leave counts, kicks, the watchlist and the blacklist note."),
        { type = "checkbox", name = "Open the report at login when there are new hoppers",
          getFunc = function() return sv.openWindowOnLogin end, setFunc = function(v) sv.openWindowOnLogin = v end,
          default = defaults.openWindowOnLogin },
    }
    options[#options + 1] = { type = "submenu", name = "Bank hoppers and watchlist", state = function() return sv.enabled end, controls = controls }
end

-- One guild's hopper settings, inside that guild's Rules submenu.
function HopperWatch:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local list = {
        { type = "header", name = "Bank hoppers and watchlist" },
        { type = "slider", name = "Flag if they leave within (hours)", min = 1, max = 336, step = 1,
          getFunc = function() return g.maxHours end, setFunc = function(v) g.maxHours = v end, default = defaults.maxHours },
        { type = "checkbox", name = "Also list people who were kicked", getFunc = function() return g.countKicks end,
          setFunc = function(v) g.countKicks = v end, default = defaults.countKicks },
        { type = "checkbox", name = "Add hoppers to the watchlist automatically", getFunc = function() return g.autoWatchlist end,
          setFunc = function(v) g.autoWatchlist = v end, default = defaults.autoWatchlist },
        { type = "editbox", name = "Blacklist note", tooltip = "<<1>> is how long they stayed.",
          getFunc = function() return g.blacklistNote end, setFunc = function(v) g.blacklistNote = v end, default = defaults.blacklistNote },
        { type = "checkbox", name = "Alert when a watchlisted person joins", getFunc = function() return g.alertOnWatchlistJoin end,
          setFunc = function(v) g.alertOnWatchlistJoin = v end, default = defaults.alertOnWatchlistJoin },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
end
