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
        U.Alert(zo_strformat("Watched: <<1>> just joined <<2>>. Note: <<3>>", displayName, U.GuildName(guildId), watch.reason), { tab = "watchlist", level = "bad" })
        return
    end
    -- 1.34.25 (Albert): people on another of your guilds' blacklists count as watched too.
    local bans = self:GetBlacklistedIn(displayName, guildId)
    if #bans > 0 then
        U.Alert(zo_strformat("Blacklisted: <<1>> just joined <<2>>. On the <<3>> blacklist: <<4>>", displayName, U.GuildName(guildId),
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
                    -- 2026.12.13.12: who blacklisted them and when, from the guild history (Modules/BlacklistBy.lua)
                    local by = GT:GetModule("blacklistby"):Get(guildId, accountName)
                    person.bans[#person.bans + 1] = { guildId = guildId, note = note or "", who = by and by.who, ts = by and by.ts }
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
    -- 2026.12.13.26 (Albert, C5): one alert and one inbox notice, saying both things.
    local watch = g.autoWatchlist and not oldFind and not self:GetWatch(name)
    if live then
        local text = zo_strformat("Hopper: <<1>> left <<2>> <<3>> after joining.", name, record.guildName, stay)
        if watch then text = text .. " Added to your watchlist." end
        U.Alert(text, { tab = "watchlist", level = "warn" })
    end
    if watch then
        local reason = zo_strformat("left <<1>> after <<2>> (<<3>>)", record.guildName, stay, os.date("%Y-%m-%d", ts))
        self:AddWatch(name, reason)
        GT.AutoLog:RecordWatchlist(guildId, name, zo_strformat("joined <<1>>, left <<2>> later on <<3>> (limit <<4>>h)",
            U.FormatDate(joinTs), stay, U.FormatDate(ts), g.maxHours))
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
        U.Alert(zo_strformat("<<1>> <<1[person/people]>> joined and left again quickly since your last login. /fgt badguys", fresh), { tab = "watchlist", level = "warn" })
        if self.sv.openWindowOnLogin and FurysGuildToolset_Report:IsHidden() then GT.Report:Show("watchlist") end
    end
    for _, seen in ipairs(self.returnedWhileAway) do
        if U.IsMember(seen.guildId, seen.name) and GT:IsAlertGuild(seen.guildId) then
            U.Alert(zo_strformat("Bad Guys: <<1>> joined <<2>> while you were offline.", seen.name, U.GuildName(seen.guildId)), { tab = "watchlist", level = "bad" })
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

-- 2026.12.13.26: the open hops themselves, for the Command Center line.
function HopperWatch:OpenRecords()
    local list = {}
    for _, record in ipairs(self.sv.records) do
        if record.status == "open" and GT:IsAlertGuild(record.guildId) then list[#list + 1] = record end
    end
    return list
end

function HopperWatch:GetVisibleRecords()
    local list = {}
    for _, record in ipairs(self.sv.records) do
        if GT:IsAlertGuild(record.guildId) then list[#list + 1] = record end
    end
    table.sort(list, function(a, b) return a.leaveTs > b.leaveTs end)
    return list
end

-- The Bad Guys tab (2026.12.11.04, Albert: hoppers, watchlist and blacklists in one tab, "Bad Guys").
-- One row per person. entry = { name, watch = watchlist entry or nil, bans = { { guildId, note } },
-- hops = hopper records not dismissed, newest first }. A hop in a guild that has blacklisted them
-- since is marked blacklisted here, as the old Bank hoppers tab did.
function HopperWatch:GetWatchEntries()
    return GT.Report:Cached("hoppers:watchentries", function()
        local byKey = {}
        local list = {}
        local function Entry(key, name)
            local entry = byKey[key]
            if not entry then
                entry = { name = name, bans = {}, hops = {} }
                byKey[key] = entry
                list[#list + 1] = entry
            end
            return entry
        end
        for key, watch in pairs(self.sv.watchlist) do Entry(key, watch.name).watch = watch end
        for key, person in pairs(self:GetBlacklists()) do Entry(key, person.name).bans = person.bans end
        if self.sv.enabled then
            for _, record in ipairs(self:GetVisibleRecords()) do
                if record.status == "open" and U.IsPlayerInGuild(record.guildId) and self:IsOnGuildBlacklist(record.guildId, record.name) then
                    record.status = "blacklisted"
                end
                if record.status ~= "dismissed" then
                    local hops = Entry(zo_strlower(record.name), record.name).hops
                    hops[#hops + 1] = record
                end
            end
        end
        local sort = self.watchSort or { key = "added", desc = true }
        local function Value(e)
            if sort.key == "name" then return zo_strlower(e.name)
            elseif sort.key == "level" then return zo_strlower(self:LevelText(e))
            elseif sort.key == "note" then return zo_strlower(self:NoteText(e, true))
            elseif sort.key == "by" then return zo_strlower(self:ByText(e, true))
            end
            return self:LatestTs(e)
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

-- Newest of their last hop, when you started watching them and when they were blacklisted
-- (0: blacklisted before your saved guild history starts, nothing else).
function HopperWatch:LatestTs(entry)
    local ts = entry.watch and entry.watch.ts or 0
    if entry.hops[1] and entry.hops[1].leaveTs > ts then ts = entry.hops[1].leaveTs end
    for _, ban in ipairs(entry.bans) do
        if ban.ts and ban.ts > ts then ts = ban.ts end
    end
    return ts
end

-- 2026.12.13.12 (Albert): who blacklisted them. One guild: "@Furyous"; several: "@Furyous (nUber),
-- @Katria_Kitten (nUber Vets)"; "unknown" when it was before your saved guild history.
-- Empty for people who are not blacklisted. plain = without colors.
function HopperWatch:ByText(entry, plain)
    local parts = {}
    local several = #entry.bans > 1
    for _, ban in ipairs(entry.bans) do
        local who = ban.who or (plain and "unknown" or "|c8A86B0unknown|r")
        if several then
            local guild = "(" .. U.GuildName(ban.guildId) .. ")"
            who = who .. " " .. (plain and guild or ("|c8A86B0" .. guild .. "|r"))
        end
        parts[#parts + 1] = who
    end
    return table.concat(parts, ", ")
end

-- Hops not covered by a blacklist yet (status "open").
local function OpenHops(entry)
    local list = {}
    for _, record in ipairs(entry.hops) do
        if record.status == "open" then list[#list + 1] = record end
    end
    return list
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

-- "Blacklisted: nUber, Alpha; Hopper: Beta (new); Watch". In words, so color is never needed.
function HopperWatch:LevelText(entry)
    local parts = {}
    if #entry.bans > 0 then
        local guilds = {}
        for _, ban in ipairs(entry.bans) do guilds[#guilds + 1] = U.GuildName(ban.guildId) end
        parts[#parts + 1] = "Blacklisted: " .. table.concat(guilds, ", ")
    end
    local open = OpenHops(entry)
    if #open > 0 then
        local guilds = {}
        for _, record in ipairs(open) do guilds[#guilds + 1] = record.guildName end
        parts[#parts + 1] = "Hopper: " .. table.concat(guilds, ", ") .. " (new)"
    end
    if entry.watch then parts[#parts + 1] = "Watch" end
    return table.concat(parts, "; ")
end

local function HopText(record)
    return zo_strformat("<<1>> <<2>> after <<3>>", record.kicked and "kicked from" or "left", record.guildName,
        U.FormatDuration(record.leaveTs - record.joinTs))
end

-- Blacklist notes, then the hops, then the watch reason.
function HopperWatch:NoteText(entry, plain)
    local parts = {}
    if #entry.bans > 0 then parts[#parts + 1] = self:BanText(entry, plain) end
    for _, record in ipairs(entry.hops) do parts[#parts + 1] = HopText(record) end
    if entry.watch and (entry.watch.reason or "") ~= "" then
        parts[#parts + 1] = (#parts > 0 and "watch: " or "") .. entry.watch.reason
    end
    return table.concat(parts, plain and "; " or "  ")
end

-- 2026.12.11.07 (Albert): Show, Guild and the search box narrow the Bad Guys list.
local SHOW_CHOICES = {
    { id = "all", label = "Everyone" },
    { id = "bans", label = "Blacklisted" },
    { id = "hops", label = "New hoppers" },
    { id = "watch", label = "Watched" },
}

function HopperWatch:Filter()
    local f = self.sv.badFilter
    if not f then
        f = { show = "all", guildId = 0, search = "" }
        self.sv.badFilter = f
    end
    return f
end

function HopperWatch:Matches(e)
    local f = self:Filter()
    if f.show == "bans" and #e.bans == 0 then return false end
    if f.show == "hops" and #OpenHops(e) == 0 then return false end
    if f.show == "watch" and not e.watch then return false end
    if GT.Report.GuildsText(f.guildId, "") ~= "" then
        -- one or several guilds (2026.12.11.09): blacklisted there, or hopped there (the watchlist belongs to no guild)
        local found = false
        for _, ban in ipairs(e.bans) do if GT.Report.GuildShown(f.guildId, ban.guildId) then found = true end end
        for _, record in ipairs(e.hops) do if GT.Report.GuildShown(f.guildId, record.guildId) then found = true end end
        if not found then return false end
    end
    local search = zo_strlower(zo_strtrim(f.search or ""))
    if search ~= "" then
        local text = zo_strlower(e.name .. " " .. self:NoteText(e, true) .. " " .. self:ByText(e, true))
        if not text:find(search, 1, true) then return false end
    end
    return true
end

function HopperWatch:GetShownEntries()
    local list = {}
    for _, e in ipairs(self:GetWatchEntries()) do
        if self:Matches(e) then list[#list + 1] = e end
    end
    return list
end

function HopperWatch:WatchlistTabExportLines()
    local lines = { "Member\tLevel\tBlacklisted by\tNote\tWhen" }
    for _, e in ipairs(self:GetShownEntries()) do
        local ts = self:LatestTs(e)
        lines[#lines + 1] = table.concat({ e.name, self:LevelText(e), self:ByText(e, true), (self:NoteText(e, true):gsub("[\t\n]", " ")),
            ts > 0 and U.FormatDate(ts) or "" }, "\t")
    end
    return lines
end

HopperWatch.watchColumns = {
    { title = "Member", width = 180, sort = "name" },
    { title = "Level", width = 240, sort = "level", tip = "Blacklisted: on the game's blacklist of the guilds named, which keeps them out. Hopper (new): joined and left soon after, nothing done yet. Watch: on your own watchlist, which only you see and which blocks nothing." },
    { title = "Blacklisted by", width = 200, sort = "by", tip = "Who put them on the blacklist, from the guild history. With several guilds, the guild follows each name. Unknown: they were blacklisted before the guild history saved on your PC starts, and the game can't tell who did it." },
    { title = "Note", width = 330, sort = "note", tip = "Why they are here: each guild's blacklist note, how long they stayed when they hopped, and your watch reason. A guild's blacklist only shows if your rank there can see it." },
    { title = "When", width = 110, sort = "added", tip = "The newest of: when they were blacklisted, their last hop, or when you started watching them. Empty when they were blacklisted before your saved guild history starts." },
}

-- 2026.12.17.05 (Albert, G7): Edit blacklist note and Remove from blacklist, like the game's
-- Blacklist screen, for each guild blacklist they are on where your rank has Manage Blacklist.
-- The entry is looked up by name at the click: the list can change while the menu is open.
local function BlacklistIndex(guildId, name)
    local wanted = zo_strlower(name)
    for i = 1, GetNumGuildBlacklistEntries(guildId) do
        local accountName = GetGuildBlacklistInfoAt(guildId, i)
        if zo_strlower(accountName or "") == wanted then return i end
    end
    return nil
end

local function BlacklistResult(guildId, name, result, what)
    if ZO_GuildRecruitment_Manager.IsBlacklistResultSuccessful(result) then
        U.Print("%s %s in %s.", name, what, U.GuildName(guildId))
    else
        U.Print("%s: %s", U.GuildName(guildId), GetString("SI_GUILDBLACKLISTRESPONSE", result))
    end
    zo_callLater(function() GT.Report:RefreshIfShown() end, 500)
end

function HopperWatch:BlacklistEditItems(name, bans)
    local items = {}
    local several = #bans > 1
    for _, ban in ipairs(bans) do
        local guildId = ban.guildId
        if U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) then
            local where = several and (" (" .. U.GuildName(guildId) .. ")") or ""
            items[#items + 1] = { label = "Edit blacklist note" .. where,
                tip = "Opens the game's Edit Note box for " .. name .. "'s blacklist note in " .. U.GuildName(guildId) .. ".",
                fn = function()
                    local index = BlacklistIndex(guildId, name)
                    if not index then U.Print("%s is no longer on the %s blacklist.", name, U.GuildName(guildId)) return end
                    local _, current = GetGuildBlacklistInfoAt(guildId, index)
                    ZO_Dialogs_ShowDialog("EDIT_NOTE", { displayName = name, note = current or "", changedCallback = function(_, newNote)
                        local i = BlacklistIndex(guildId, name)   -- again: the list can change while the box is open
                        if not i then U.Print("%s is no longer on the %s blacklist. Nothing was written.", name, U.GuildName(guildId)) return end
                        BlacklistResult(guildId, name, SetGuildBlacklistNote(guildId, i, newNote), "has a new blacklist note")
                    end })
                end }
            items[#items + 1] = { label = "Remove from blacklist" .. where .. " (asks first)",
                tip = "Takes " .. name .. " off the " .. U.GuildName(guildId) .. " blacklist, so they can apply and be invited again.",
                fn = function()
                    GT.Theme.Confirm("Remove from blacklist?", string.format("Take %s off the %s blacklist?\n\nNote: %s", name, U.GuildName(guildId),
                        ban.note ~= "" and ban.note or "none"), "Remove", function()
                        local index = BlacklistIndex(guildId, name)
                        if not index then U.Print("%s is no longer on the %s blacklist.", name, U.GuildName(guildId)) return end
                        BlacklistResult(guildId, name, RemoveFromGuildBlacklist(guildId, index), "is off the blacklist")
                    end)
                end }
        end
    end
    return items
end

function HopperWatch:WatchlistTabRows()
    local rows = {}
    for _, e in ipairs(self:GetShownEntries()) do
        local name = e.name
        local open = OpenHops(e)
        local actions = {}
        for _, record in ipairs(open) do
            actions[#actions + 1] = { label = "Dismiss hopper (" .. record.guildName .. ")", tip = "Takes this hop off the list: you decided it was nothing.", fn = function()
                record.status = "dismissed"
                GT.Report:RefreshIfShown()
            end }
        end
        if e.watch then
            actions[#actions + 1] = { label = "Stop watching", tip = "Takes them off your watchlist. They stay here while they are blacklisted or a new hopper.", fn = function() self:RemoveWatch(name) end }
        else
            -- 2026.12.11.06 (Albert): anyone here can be watched, blacklisted ones too.
            actions[#actions + 1] = { label = "Add to watchlist", tip = "Adds them to your own watchlist, shared by all your guilds, with their note as the reason. You get an alert if they join any of your guilds.", fn = function()
                self:AddWatch(name, self:NoteText(e, true))
            end }
        end
        -- Kick and blacklist starts with the hopper note, or the watch reason; the watch entry goes
        -- once the blacklist worked (Actions.Blacklist).
        local note = open[1] and self:BlacklistNote(open[1]) or e.watch and e.watch.reason or nil
        for _, item in ipairs(GT.Report.ContactItems(name, { note = note })) do actions[#actions + 1] = item end
        for _, item in ipairs(self:BlacklistEditItems(name, e.bans)) do actions[#actions + 1] = item end
        local tip = {}
        for _, ban in ipairs(e.bans) do
            local by = ban.who and string.format(" by %s on %s", ban.who, U.FormatDate(ban.ts)) or " (by whom is unknown)"
            tip[#tip + 1] = string.format("Blacklisted in %s%s: %s", U.GuildName(ban.guildId), by, ban.note ~= "" and ban.note or "no note")
        end
        for _, record in ipairs(e.hops) do
            tip[#tip + 1] = string.format("%s %s: joined %s, %s %s", record.status == "open" and "New hopper in" or "Hopped", record.guildName,
                U.FormatDate(record.joinTs), record.kicked and "kicked" or "left", U.FormatDate(record.leaveTs))
        end
        if e.watch then tip[#tip + 1] = "On your watchlist since " .. U.FormatDate(e.watch.ts) .. ": " .. (e.watch.reason or "") end
        local ts = self:LatestTs(e)
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { name, self:LevelText(e), self:ByText(e), self:NoteText(e), ts > 0 and U.FormatAgo(ts) or "" },
            tooltip = table.concat(tip, "\n"),
            key = name, sel = { name = name, watched = e.watch ~= nil, note = (e.watch and e.watch.reason) or self:NoteText(e, true) },   -- 2026.12.11.09
        }, actions)
    end
    return rows
end

-- 2026.12.11.09: what the "N selected" button offers on the Bad Guys tab. list = { { name =,
-- watched =, note = }, ... }. Each asks first; blacklisting goes one person at a time.
function HopperWatch:BulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    local add, stop = {}, {}
    for _, entry in ipairs(list) do
        if entry.watched then stop[#stop + 1] = entry else add[#add + 1] = entry end
    end
    if #add > 0 then
        items[#items + 1] = { label = string.format("Add %d to watchlist (asks first)", #add), fn = function()
            GT.Theme.Confirm("Add to watchlist", string.format("Add %d %s to your watchlist, each with their note as the reason?\n\n%s",
                #add, #add == 1 and "person" or "people", GT.Report.NameList(add)), "Add", function()
                for _, entry in ipairs(add) do self:AddWatch(entry.name, entry.note) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end)
        end }
    end
    if #stop > 0 then
        items[#items + 1] = { label = string.format("Stop watching %d (asks first)", #stop), fn = function()
            GT.Theme.Confirm("Stop watching", string.format("Take %d %s off your watchlist?\n\n%s",
                #stop, #stop == 1 and "person" or "people", GT.Report.NameList(stop)), "Stop watching", function()
                for _, entry in ipairs(stop) do self:RemoveWatch(entry.name) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end, nil, "danger")
        end }
    end
    local first = true
    for _, guildId in ipairs(U.GetGuildIds()) do
        if U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) then
            local gid = guildId
            local targets = {}
            for _, entry in ipairs(list) do
                if not self:IsOnGuildBlacklist(gid, entry.name) and entry.name ~= GetDisplayName() then targets[#targets + 1] = entry end
            end
            if #targets > 0 then
                items[#items + 1] = { divider = first, label = string.format("Blacklist %d in %s (asks first)", #targets, U.GuildName(gid)), fn = function()
                    GT.Theme.Confirm("Blacklist in " .. U.GuildName(gid),
                        string.format("Add %d %s to the blacklist of %s, each with their note here as the blacklist note?\n\n%s\n\nNobody is kicked and no mail is sent: use a row's own menu for that. They are added one at a time, about %d seconds in all.",
                            #targets, #targets == 1 and "person" or "people", U.GuildName(gid), GT.Report.NameList(targets),
                            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
                        "Blacklist " .. #targets, function()
                            GT.Report:RunBulk(GT.Report:GetTab("watchlist"), "Blacklist in " .. U.GuildName(gid), targets, function(entry)
                                return GT.Actions.Blacklist(gid, entry.name, entry.note or "", true)
                            end)
                        end, nil, "danger")
                end }
                first = false
            end
        end
    end
    return items
end

function HopperWatch:WatchlistTabSummary()
    local watched, banned, hoppers = 0, 0, 0
    for _, e in ipairs(self:GetWatchEntries()) do
        if e.watch then watched = watched + 1 end
        if #e.bans > 0 then banned = banned + 1 end
        if #OpenHops(e) > 0 then hoppers = hoppers + 1 end
    end
    local text = string.format("Blacklisted in your guilds: %d. New hoppers: %d. Watched: %d.", banned, hoppers, watched)
    local shown = #self:GetShownEntries()
    if shown < #self:GetWatchEntries() then text = string.format("Showing %d. ", shown) .. text end
    if not self.sv.enabled then return text .. " Hoppers show once the hopper report is on." end
    local limits = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then limits[#limits + 1] = string.format("%s %dh", U.GuildName(guildId), self:G(guildId).maxHours) end
    end
    if #limits > 0 then text = text .. " Hopper limit: " .. table.concat(limits, ", ") .. "." end
    return text
end

function HopperWatch:RegisterTabs()
    -- 2026.12.15 (ESOUI checker): a named local function, not a multi-line table field.
    local function WatchSort(key)
        local sort = self.watchSort or { key = "added", desc = true }
        if sort.key == key then sort.desc = not sort.desc else sort = { key = key, desc = key == "added" } end
        self.watchSort = sort
        GT.Report:RefreshIfShown()
    end
    GT.Report:RegisterTab({
        id = "watchlist",
        -- 1.34.25: Blacklist (was Watchlist). 2026.12.11.04 (Albert): Bad Guys, with the Bank hoppers tab in it.
        tip = "Everyone to keep out or keep an eye on: blacklisted in your guilds, new bank hoppers and your own watchlist.",
        title = function()
            local new = self.sv.enabled and self:CountOpen() or 0
            if new > 0 then return string.format("Bad Guys (%d, %d new)", #self:GetWatchEntries(), new) end
            return string.format("Bad Guys (%d)", #self:GetWatchEntries())
        end,
        about = {
            "One list with a level for each person. Blacklisted: on the game's blacklist of the guilds named, which keeps them out. Hopper (new): joined one of your guilds and left again soon after, often to empty the bank. Watch: on your own watchlist, shared by all your guilds, which only you see and which blocks nothing.",
            "Blacklisted by: the officer who put them on each guild's blacklist, read from the guild history and kept for good. Unknown: blacklisted before the history saved on your PC starts, or in a guild not ticked under Guilds to get alerts from.",
            "Right-click someone to dismiss a hop, watch them or stop watching them, or kick and blacklist them. Blacklisting someone moves them up: the hopper note or your watch reason fills in the reason box.",
            "Hoppers need Bank hoppers turned on. How soon a leave counts (48 hours to start), and the alert when someone here joins, are set for each guild on the Guild rules settings page.",
        },
        emptyText = function()
            if #self:GetWatchEntries() > 0 then return "Nobody here matches Show, Guild and the search box. Set Show to Everyone, Guild to All guilds, or clear the search." end
            return "No bad guys: nobody is blacklisted in your guilds, a new hopper or on your watchlist."
        end,
        searchable = true,
        searchText = self:Filter().search,
        OnSearchChanged = function(text) self:Filter().search = text end,
        columns = HopperWatch.watchColumns,
        sortKey = function()
            local sort = self.watchSort or { key = "added", desc = true }
            return sort.key, sort.desc
        end,
        OnSort = WatchSort,
        GetSummary = function() return self:WatchlistTabSummary() end,
        GetExportLines = function() return self:WatchlistTabExportLines() end,
        GetRows = function() return self:WatchlistTabRows() end,
        selectable = true,   -- 2026.12.11.09: Ctrl-click / Shift-click picks several people
        GetBulkItems = function(list) return self:BulkItems(list) end,
        footer = function() return {
            GT.Report.ChoiceButton("Show: ", SHOW_CHOICES, self:Filter().show,
                "Show everyone, or only the blacklisted, the new hoppers or the people you watch.", function(id) self:Filter().show = id end),
            GT.Report.GuildChoiceButton(self:Filter().guildId,
                "Show everyone, or only people blacklisted in or hopped from the guilds you tick. Your watchlist belongs to no guild, so watch-only people show under All guilds.",
                function(value) self:Filter().guildId = value end, true),
            { label = "Blacklist all new hoppers", tip = "Blacklists every new hopper on this list in the guild they hopped. Asks first.", fn = function()
                local targets = {}
                for _, record in ipairs(self.sv.records) do
                    if record.status == "open" and U.IsPlayerInGuild(record.guildId) and GT:IsAlertGuild(record.guildId) then targets[#targets + 1] = record end
                end
                if #targets == 0 then U.Print("No new hoppers to blacklist.") return end
                A.Confirm("Blacklist hoppers", zo_strformat("Add <<1>> <<1[person/people]>> to your guild blacklists?", #targets)
                    .. "\n\nIn guilds where Mail members you blacklist is on, each of them is mailed the reason.", function()
                    for _, record in ipairs(targets) do self:BlacklistRecord(record) end
                end)
            end },
        } end,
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
        { type = "checkbox", name = "Alert when a watched or blacklisted person joins", tooltip = "Anyone on your watchlist, or anyone blacklisted in another of your guilds, joining this guild.", getFunc = function() return g.alertOnWatchlistJoin end,
          setFunc = function(v) g.alertOnWatchlistJoin = v end, default = defaults.alertOnWatchlistJoin },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
end
