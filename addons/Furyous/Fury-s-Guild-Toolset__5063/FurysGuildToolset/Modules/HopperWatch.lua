-- Hopper Watch: reports people who join a guild and leave again within X hours (usually
-- looking for an open bank), lets you blacklist them, and keeps an account-wide watchlist
-- that warns you when a known hopper joins any of your other guilds.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions

local HopperWatch = GT:RegisterModule("hoppers", {})
HopperWatch.inner = {}   -- what the Hopper Watch files share
local I = HopperWatch.inner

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
