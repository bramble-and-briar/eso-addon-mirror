-- Hopper Watch: the Bad Guys list, one entry per name, its texts, filter and export. See HopperWatch.lua.

local GT = FurysGuildToolset
local U = GT.Util
local HopperWatch = GT:GetModule("hoppers")
local I = HopperWatch.inner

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

I.OpenHops = OpenHops
