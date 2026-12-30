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
    enabled = false,   -- every feature starts turned off on a new install
    maxHours = 48,
    countKicks = false,
    autoWatchlist = false,
    alertOnWatchlistJoin = false,
    openWindowOnLogin = false,
    blacklistNote = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPER_JOINED_AND_LEFT_WITHIN),
    joins = {},        -- [guildId][displayName] = join timestamp
    records = {},      -- list of { id, guildId, guildName, name, joinTs, leaveTs, kicked, status }
    watchlist = {},    -- [lowercase displayName] = { name, reason, ts }
}

-- Settings each guild has its own copy of (see GT:GuildSettings).
HopperWatch.guildKeys = { "maxHours", "countKicks", "autoWatchlist", "alertOnWatchlistJoin", "blacklistNote" }

-- An officer kicking someone and inviting them back within this time (fixing a rank, for example) is
-- not a new member, so leaving soon after doesn't make them a hopper.
local REJOIN_S = 10 * 60
-- Hoppers found when the log is worked out again (gap check, Rescan) that left longer ago than this
-- come in dismissed and are not added to the watchlist.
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
    -- Once: an early gap check rebuilt the hopper report and every record came back
    -- "open". One on the guild's blacklist is blacklisted again; one found from weeks-old history
    -- (made more than 7 days after the leave) is dismissed.
    if self.sv.hopperFix ~= 1 then
        self.sv.hopperFix = 1
        for _, record in ipairs(self.sv.records) do
            local open = record.status == "open" and record.createdAt and record.leaveTs
            if open and U.IsPlayerInGuild(record.guildId) and self:IsOnGuildBlacklist(record.guildId, record.name) then
                record.status = "blacklisted"
            elseif open and record.createdAt - record.leaveTs > OLD_FIND_S then
                record.status = "dismissed"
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

-- Watchlist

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
        U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_WATCHED_JUST_JOINED_NOTE), displayName, U.GuildName(guildId), watch.reason),
            { tab = "watchlist", level = "bad" })
        return
    end
    -- People on another of your guilds' blacklists count as watched too.
    local bans = self:GetBlacklistedIn(displayName, guildId)
    if #bans > 0 then
        U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_JUST_JOINED_ON_THE_BLACKLIST), displayName, U.GuildName(guildId),
            U.GuildName(bans[1].guildId), bans[1].note ~= "" and bans[1].note or GetString(SI_FURYSGUILDTOOLSET_NO_NOTE)),
                { tab = "watchlist", level = "bad" })
    end
end

-- Everyone on the blacklists of your guilds. [lowercase name] = { name, bans = { { guildId, note },
-- ... } }. Read once per redraw of the window. Guilds whose blacklist you can't see add nobody.
function HopperWatch:GetBlacklists()
    return GT.Report:Cached("hoppers:blacklists", function()
        local people = {}
        for _, guildId in ipairs(U.GetGuildIds()) do
            for i = 1, GetNumGuildBlacklistEntries(guildId) do
                local accountName, note = GetGuildBlacklistInfoAt(guildId, i)
                if accountName and accountName ~= "" then
                    local key = zo_strlower(accountName)
                    people[key] = people[key] or { name = accountName, bans = {} }
                    local person = people[key]
                    -- Who blacklisted them and when, from the guild history (Modules/BlacklistBy.lua)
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

-- History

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
    if not isLive and not GT.History:IsCaughtUp(GUILD_HISTORY_EVENT_CATEGORY_ROSTER, guildId)
            and (self:GetWatch(name) or #self:GetBlacklistedIn(name, guildId) > 0) then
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
    -- One alert and one inbox notice, saying both things.
    local watch = g.autoWatchlist and not oldFind and not self:GetWatch(name)
    if live then
        local text = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_HOPPER_LEFT_AFTER_JOINING), name, record.guildName, stay)
        if watch then text = text .. GetString(SI_FURYSGUILDTOOLSET_ADDED_TO_YOUR_WATCHLIST) end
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
        if record.status == "open" and record.createdAt >= self.sessionStart and GT:IsAlertGuild(record.guildId) then
            fresh = fresh + 1
        end
    end
    if fresh > 0 then
        U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_JOINED_AND_LEFT_AGAIN_QUICKLY_SINCE), fresh),
            { tab = "watchlist", level = "warn" })
        if self.sv.openWindowOnLogin and FurysGuildToolset_Report:IsHidden() then
            GT.Report:Show("watchlist")
        end
    end
    for _, seen in ipairs(self.returnedWhileAway) do
        if U.IsMember(seen.guildId, seen.name) and GT:IsAlertGuild(seen.guildId) then
            U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_BAD_GUYS_JOINED_WHILE_YOU_WERE), seen.name, U.GuildName(seen.guildId)),
                { tab = "watchlist", level = "bad" })
        end
    end
    self.returnedWhileAway = {}
end

-- Recomputes the hopper report from the History log (used by /gt reset).
function HopperWatch:RebuildFromLog(entries)
    -- Turned off: the saved joins and records stay as they are.
    if not self.sv.enabled then return 0 end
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
    -- What you already did with a hopper (blacklisted, dismissed) is kept.
    for _, record in ipairs(self.sv.records) do
        local old = oldRecords[record.id]
        if old then record.status, record.createdAt = old.status, old.createdAt end
    end
    return self:CountOpen()
end

-- Once: an early gap check worked the hoppers out again from months of history and
-- added everyone who had ever left quickly to the watchlist (and the Auto tab) with today's date.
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
            if e.kind == "watchlist" and Stale((e.reason or ""):match(AUTOLOG_REASON), e.ts) then
                table.remove(autoLog.entries, i)
            end
        end
    end
    if removed > 0 then
        self.watchFixNote = string.format(GetString(SI_FURYSGUILDTOOLSET_WATCHLIST_REMOVED_PEOPLE_THE_HISTORY_GAP),
            string.format(GetString(removed == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), removed))
    end
end

-- Blacklist helpers

function HopperWatch:BlacklistNote(record)
    return zo_strformat(self:G(record.guildId).blacklistNote, U.FormatDuration(record.leaveTs - record.joinTs))
end

-- The guild's blacklist is read once per redraw of the window, not once per row.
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
    if A.BlacklistAndMail(record.guildId, record.name, self:BlacklistNote(record)) then
        self:MarkBlacklisted(record)
    end
end

-- Report tabs

function HopperWatch:CountOpen()
    local n = 0
    for _, record in ipairs(self.sv.records) do
        if record.status == "open" and GT:IsAlertGuild(record.guildId) then n = n + 1 end
    end
    return n
end

-- The open hops themselves, for the Command Center line.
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

-- The Bad Guys tab.
-- One row per person. entry = { name, watch = watchlist entry or nil, bans = { { guildId, note } },
-- hops = hopper records not dismissed, newest first }.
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
                if record.status == "open" and U.IsPlayerInGuild(record.guildId)
                        and self:IsOnGuildBlacklist(record.guildId, record.name) then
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

-- Who blacklisted them. One guild: "@Furyous"; several: "@Furyous (nUber), @Katria_Kitten (nUber
-- Vets)"; "unknown" when it was before your saved guild history. Empty for people who are not
-- blacklisted. plain = without colors.
function HopperWatch:ByText(entry, plain)
    local parts = {}
    local several = #entry.bans > 1
    for _, ban in ipairs(entry.bans) do
        local who = ban.who or (plain and (GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)) or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN_2))
        if several then
            local guild = "(" .. U.GuildName(ban.guildId) .. ")"
            who = who .. " " .. (plain and guild or ("|c" .. GT.Theme.HEX.MUTED .. guild .. "|r"))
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
        parts[#parts + 1] = plain and (guild .. ": " .. note) or ("|c" .. GT.Theme.HEX.BAD .. guild .. ":|r " .. note)
    end
    return table.concat(parts, plain and "; " or "  ")
end

-- "Blacklisted: nUber, Alpha; Hopper: Beta (new); Watch". In words, so color is never needed.
function HopperWatch:LevelText(entry)
    local parts = {}
    if #entry.bans > 0 then
        local guilds = {}
        for _, ban in ipairs(entry.bans) do guilds[#guilds + 1] = U.GuildName(ban.guildId) end
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_GUILDS), table.concat(guilds, ", "))
    end
    local open = OpenHops(entry)
    if #open > 0 then
        local guilds = {}
        for _, record in ipairs(open) do guilds[#guilds + 1] = record.guildName end
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_HOPPER_GUILDS_NEW), table.concat(guilds, ", "))
    end
    if entry.watch then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_WATCH) end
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

-- Show, Guild and the search box narrow the Bad Guys list.
local SHOW_CHOICES = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYONE) },
    { id = "bans", label = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED) },
    { id = "hops", label = GetString(SI_FURYSGUILDTOOLSET_NEW_HOPPERS) },
    { id = "watch", label = GetString(SI_FURYSGUILDTOOLSET_WATCHED) },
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
        -- one or several guilds: blacklisted there, or hopped there (the watchlist belongs to no
        -- guild)
        local found = false
        for _, ban in ipairs(e.bans) do
            if GT.Report.GuildShown(f.guildId, ban.guildId) then
                found = true
            end
        end
        for _, record in ipairs(e.hops) do
            if GT.Report.GuildShown(f.guildId, record.guildId) then
                found = true
            end
        end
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
    { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 180, sort = "name" },
    { title = GetString(SI_FURYSGUILDTOOLSET_LEVEL), width = 240, sort = "level",
        tip = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_ON_THE_GAME_S_BLACKLIST) },
    { title = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_BY), width = 200, sort = "by",
        tip = GetString(SI_FURYSGUILDTOOLSET_WHO_PUT_THEM_ON_THE_BLACKLIST) },
    { title = GetString(SI_FURYSGUILDTOOLSET_NOTE), width = 330, sort = "note",
        tip = GetString(SI_FURYSGUILDTOOLSET_WHY_THEY_ARE_HERE_EACH_GUILD) },
    { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 110, sort = "added",
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_NEWEST_OF_WHEN_THEY_WERE) },
}

-- Edit blacklist note and Remove from blacklist, like the game's Blacklist screen, for each guild
-- blacklist they are on where your rank has Manage Blacklist. The entry is looked up by name at the
-- click: the list can change while the menu is open.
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
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IN_5), name, what, U.GuildName(guildId))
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
            items[#items + 1] = { label = several
                and string.format(GetString(SI_FURYSGUILDTOOLSET_EDIT_BLACKLIST_NOTE_GUILD), U.GuildName(guildId))
                or GetString(SI_FURYSGUILDTOOLSET_EDIT_BLACKLIST_NOTE),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GAME_S_EDIT_NOTE_BOX_FOR), name, U.GuildName(guildId)),
                fn = function()
                    local index = BlacklistIndex(guildId, name)
                    if not index then
                        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST), name, U.GuildName(guildId))
                        return
                    end
                    local _, current = GetGuildBlacklistInfoAt(guildId, index)
                    ZO_Dialogs_ShowDialog("EDIT_NOTE", { displayName = name, note = current or "", changedCallback = function(_, newNote)
                        local i = BlacklistIndex(guildId, name)   -- again: the list can change while the box is open
                        if not i then
                            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST_2), name, U.GuildName(guildId))
                            return
                        end
                        BlacklistResult(guildId, name, SetGuildBlacklistNote(guildId, i, newNote),
                            GetString(SI_FURYSGUILDTOOLSET_HAS_A_NEW_BLACKLIST_NOTE))
                    end })
                end }
            items[#items + 1] = { label = several
                and string.format(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_GUILD_ASKS_FIRST), U.GuildName(guildId))
                or GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_ASKS_FIRST),
                tip = string.format(GetString(SI_FURYSGUILDTOOLSET_TAKES_NAME_OFF_THE_GUILD_BLACKLIST), name, U.GuildName(guildId)),
                fn = function()
                    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_BLACKLIST_2),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_OFF_THE_BLACKLIST_NOTE), name, U.GuildName(guildId),
                        ban.note ~= "" and ban.note or GetString(SI_FURYSGUILDTOOLSET_NONE)), GetString(SI_DIALOG_REMOVE), function()
                        local index = BlacklistIndex(guildId, name)
                        if not index then
                            U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_ON_THE_BLACKLIST), name, U.GuildName(guildId))
                            return
                        end
                        BlacklistResult(guildId, name, RemoveFromGuildBlacklist(guildId, index),
                            GetString(SI_FURYSGUILDTOOLSET_IS_OFF_THE_BLACKLIST))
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
            actions[#actions + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_DISMISS_HOPPER_GUILD), record.guildName),
                tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THIS_HOP_OFF_THE_LIST), fn = function()
                record.status = "dismissed"
                GT.Report:RefreshIfShown()
            end }
        end
        if e.watch then
            actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING),
                tip = GetString(SI_FURYSGUILDTOOLSET_TAKES_THEM_OFF_YOUR_WATCHLIST_THEY), fn = function() self:RemoveWatch(name) end }
        else
            -- Anyone here can be watched, blacklisted ones too.
            actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST),
                tip = GetString(SI_FURYSGUILDTOOLSET_ADDS_THEM_TO_YOUR_OWN_WATCHLIST), fn = function()
                self:AddWatch(name, self:NoteText(e, true))
            end }
        end
        -- Kick and blacklist starts with the hopper note, or the watch reason; the watch entry goes
        -- once the blacklist worked (Actions.Blacklist).
        local note = open[1] and self:BlacklistNote(open[1]) or e.watch and e.watch.reason or nil
        for _, item in ipairs(GT.Report.ContactItems(name, { note = note })) do actions[#actions + 1] = item end
        for _, item in ipairs(self:BlacklistEditItems(name, e.bans)) do actions[#actions + 1] = item end
        -- Worked out when the mouse comes over the row
        local function Tip()
        local tip = {}
        for _, ban in ipairs(e.bans) do
            local by = ban.who and string.format(GetString(SI_FURYSGUILDTOOLSET_BY_ON), ban.who, U.ShownDate(ban.ts))
                or GetString(SI_FURYSGUILDTOOLSET_BY_WHOM_IS_UNKNOWN)
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN_2), U.GuildName(ban.guildId), by, ban.note ~= ""
                and ban.note or GetString(SI_FURYSGUILDTOOLSET_NO_NOTE))
        end
        for _, record in ipairs(e.hops) do
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_JOINED_3), record.status == "open"
                and (GetString(SI_FURYSGUILDTOOLSET_NEW_HOPPER_IN)) or GetString(SI_FURYSGUILDTOOLSET_HOPPED), record.guildName,
                U.ShownDate(record.joinTs), record.kicked and "kicked" or "left", U.ShownDate(record.leaveTs))
        end
        if e.watch then
            tip[#tip + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_ON_YOUR_WATCHLIST_SINCE_DATE), U.ShownDate(e.watch.ts),
                e.watch.reason or "")
        end
        return table.concat(tip, "\n")
        end
        local ts = self:LatestTs(e)
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { name, self:LevelText(e), self:ByText(e), self:NoteText(e), ts > 0 and U.FormatAgo(ts) or "" },
            tooltip = Tip,
            key = name, sel = { name = name, watched = e.watch ~= nil, note = (e.watch and e.watch.reason) or self:NoteText(e, true) },
        }, actions)
    end
    return rows
end

-- What the "N selected" button offers on the Bad Guys tab. list = { { name =,
-- watched =, note = }, ... }. Each asks first; blacklisting goes one person at a time.
function HopperWatch:BulkItems(list)
    local items = { GT.Report.CopyNamesItem(list) }
    local add, stop = {}, {}
    for _, entry in ipairs(list) do
        if entry.watched then stop[#stop + 1] = entry else add[#add + 1] = entry end
    end
    if #add > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST_ASKS_FIRST), #add), fn = function()
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_WATCHLIST),
                string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_PEOPLE_TO_YOUR_WATCHLIST_EACH_WITH),
                string.format(GetString(#add == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #add),
                        GT.Report.NameList(add)),
                    GetString(SI_FURYSGUILDTOOLSET_ADD), function()
                for _, entry in ipairs(add) do self:AddWatch(entry.name, entry.note) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end)
        end }
    end
    if #stop > 0 then
        items[#items + 1] = { label = string.format(GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING_ASKS_FIRST), #stop), fn = function()
            GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING),
                string.format(GetString(SI_FURYSGUILDTOOLSET_TAKE_PEOPLE_OFF_YOUR_WATCHLIST),
                string.format(GetString(#stop == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY), #stop),
                        GT.Report.NameList(stop)),
                    GetString(SI_FURYSGUILDTOOLSET_STOP_WATCHING), function()
                for _, entry in ipairs(stop) do self:RemoveWatch(entry.name) end
                GT.Report:ClearSelection(GT.Report:GetTab("watchlist"))
            end, nil, "danger")
        end }
    end
    local function NotYetIn(gid)
        local targets = {}
        for _, entry in ipairs(list) do
            if not self:IsOnGuildBlacklist(gid, entry.name) and entry.name ~= GetDisplayName() then
                targets[#targets + 1] = entry
            end
        end
        return targets
    end
    local first = true
    for _, guildId in ipairs(U.GetGuildIds()) do
        if U.HasPermission(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST) then
            local gid = guildId
            local targets = NotYetIn(gid)
            if #targets > 0 then
                items[#items + 1] = { divider = first,
                    label = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_ASKS_FIRST), #targets, U.GuildName(gid)),
                    fn = function()
                    GT.Theme.Confirm(string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD), U.GuildName(gid)),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_ADD_PEOPLE_TO_THE_BLACKLIST_OF_EACH),
                            string.format(GetString(#targets == 1 and SI_FURYSGUILDTOOLSET_N_PERSON_ONE
                                        or SI_FURYSGUILDTOOLSET_N_PEOPLE_MANY),
                                    #targets),
                                U.GuildName(gid), GT.Report.NameList(targets),
                            math.ceil(#targets * GT.Report.BULK_GAP_MS / 1000)),
                        string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_N), #targets), function()
                            GT.Report:RunBulk(GT.Report:GetTab("watchlist"),
                                string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_IN_GUILD), U.GuildName(gid)),
                                    targets, function(entry)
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
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN_YOUR_GUILDS_NEW_HOPPERS), banned, hoppers, watched)
    local shown = #self:GetShownEntries()
    if shown < #self:GetWatchEntries() then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_SHOWING_N_TEXT), shown, text)
    end
    if not self.sv.enabled then
        return text .. GetString(SI_FURYSGUILDTOOLSET_HOPPERS_SHOW_ONCE_THE_HOPPER_REPORT)
    end
    local limits = {}
    for _, guildId in ipairs(U.GetGuildIds()) do
        if GT:IsAlertGuild(guildId) then
            limits[#limits + 1] = string.format("%s %dh", U.GuildName(guildId), self:G(guildId).maxHours)
        end
    end
    if #limits > 0 then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_HOPPER_LIMIT), text, table.concat(limits, ", "))
    end
    return text
end

function HopperWatch:RegisterTabs()
    -- A named local function, not a multi-line table field.
    local function WatchSort(key)
        local sort = self.watchSort or { key = "added", desc = true }
        if sort.key == key then sort.desc = not sort.desc else sort = { key = key, desc = key == "added" } end
        self.watchSort = sort
        GT.Report:RefreshIfShown()
    end
    GT.Report:RegisterTab({
        id = "watchlist",
        -- Blacklist (was Watchlist). Bad Guys, with the Bank hoppers tab in it.
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERYONE_TO_KEEP_OUT_OR_KEEP),
        title = function()
            local new = self.sv.enabled and self:CountOpen() or 0
            if new > 0 then
                return string.format(GetString(SI_FURYSGUILDTOOLSET_BAD_GUYS_NEW), #self:GetWatchEntries(), new)
            end
            return string.format(GetString(SI_FURYSGUILDTOOLSET_BAD_GUYS), #self:GetWatchEntries())
        end,
        about = {
            GetString(SI_FURYSGUILDTOOLSET_ONE_LIST_WITH_A_LEVEL_FOR),
            GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_BY_THE_OFFICER_WHO_PUT),
            GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_SOMEONE_TO_DISMISS_A),
            GetString(SI_FURYSGUILDTOOLSET_HOPPERS_NEED_BANK_HOPPERS_TURNED_ON),
        },
        emptyText = function()
            if #self:GetWatchEntries() > 0 then
                return GetString(SI_FURYSGUILDTOOLSET_NOBODY_HERE_MATCHES_SHOW_GUILD_AND)
            end
            return GetString(SI_FURYSGUILDTOOLSET_NO_BAD_GUYS_NOBODY_IS_BLACKLISTED)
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
        selectable = true,   -- Ctrl-click / Shift-click picks several people
        GetBulkItems = function(list) return self:BulkItems(list) end,
        footer = function() return {
            GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_CHOICES, self:Filter().show,
                GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_THE_BLACKLISTED), function(id) self:Filter().show = id end),
            GT.Report.GuildChoiceButton(self:Filter().guildId,
                GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERYONE_OR_ONLY_PEOPLE_BLACKLISTED),
                function(value) self:Filter().guildId = value end, true),
            { label = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_ALL_NEW_HOPPERS),
                tip = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTS_EVERY_NEW_HOPPER_ON_THIS), fn = function()
                local targets = {}
                for _, record in ipairs(self.sv.records) do
                    if record.status == "open" and U.IsPlayerInGuild(record.guildId) and GT:IsAlertGuild(record.guildId) then
                        targets[#targets + 1] = record
                    end
                end
                if #targets == 0 then
                    U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_NEW_HOPPERS_TO_BLACKLIST))
                    return
                end
                A.Confirm(GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_HOPPERS),
                    zo_strformat(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_YOUR_GUILD_BLACKLISTS), #targets)
                    .. GetString(SI_FURYSGUILDTOOLSET_IN_GUILDS_WHERE_MAIL_MEMBERS_YOU), function()
                    for _, record in ipairs(targets) do self:BlacklistRecord(record) end
                end)
            end },
        } end,
    })
end

-- Settings

function HopperWatch:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    local controls = {
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ENABLE_HOPPER_REPORT), getFunc = function() return sv.enabled end,
          setFunc = function(v) sv.enabled = v; self:UpdateEventRegistration() end, default = defaults.enabled, requiresReload = true },
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_HOW_SOON_A_LEAVE_COUNTS_KICKS) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE_4)),
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_OPEN_THE_REPORT_AT_LOGIN_WHEN_2),
          getFunc = LibFury.SvGet(sv, "openWindowOnLogin"), setFunc = LibFury.SvSet(sv, "openWindowOnLogin"),
          default = defaults.openWindowOnLogin },
    }
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_BANK_HOPPERS_AND_WATCHLIST),
        state = function() return sv.enabled end, controls = controls }
end

-- One guild's hopper settings, inside that guild's Rules submenu.
function HopperWatch:BuildGuildSettings(controls, guildId)
    local defaults = self.defaults
    local g = self:G(guildId)
    local list = {
        { type = "header", name = "Bank hoppers and watchlist" },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_FLAG_IF_THEY_LEAVE_WITHIN_HOURS), min = 1, max = 336, step = 1,
          getFunc = LibFury.SvGet(g, "maxHours"), setFunc = LibFury.SvSet(g, "maxHours"), default = defaults.maxHours },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ALSO_LIST_PEOPLE_WHO_WERE_KICKED),
            getFunc = LibFury.SvGet(g, "countKicks"),
          setFunc = LibFury.SvSet(g, "countKicks"), default = defaults.countKicks },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ADD_HOPPERS_TO_THE_WATCHLIST_AUTOMATICALLY),
            getFunc = LibFury.SvGet(g, "autoWatchlist"),
          setFunc = LibFury.SvSet(g, "autoWatchlist"), default = defaults.autoWatchlist },
        { type = "editbox", name = GetString(SI_FURYSGUILDTOOLSET_BLACKLIST_NOTE),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_IS_HOW_LONG_THEY_STAYED),
          getFunc = LibFury.SvGet(g, "blacklistNote"), setFunc = LibFury.SvSet(g, "blacklistNote"), default = defaults.blacklistNote },
        { type = "checkbox", furyRow = true, name = GetString(SI_FURYSGUILDTOOLSET_ALERT_WHEN_A_WATCHED_OR_BLACKLISTED),
            tooltip = GetString(SI_FURYSGUILDTOOLSET_ANYONE_ON_YOUR_WATCHLIST_OR_ANYONE),
                getFunc = LibFury.SvGet(g, "alertOnWatchlistJoin"),
          setFunc = LibFury.SvSet(g, "alertOnWatchlistJoin"), default = defaults.alertOnWatchlistJoin },
    }
    for _, control in ipairs(list) do controls[#controls + 1] = control end
end
