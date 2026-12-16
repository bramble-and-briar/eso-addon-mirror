-- Guild Manager: members who haven't logged in for a while. The roster says how long each member
-- has been offline. Past the limit they're listed; with warnings on they first get a mail, and only
-- once the warning has had its days (and they still haven't logged in) are they ready to remove.
-- Never listed: me, anyone at my rank or above, protected ranks, members marked away or kept.
-- Removing is always the officer's press (one member, or everyone ready with one press).

local GM = ESOC_GuildManager
local Inactive = {}
GM.Inactive = Inactive

local EVENT_NAME = "ESOCGuildManagerInactive"
local WARN_GAP_MS = 3500
local REMOVE_GAP_MS = 2000
local REMOVE_CHECK_MS = 4000

local job -- { guildId, kind, list, index, done, failed, callback }

function Inactive.RankNames(guildId)
    local names = {}
    for i = 1, (GM.Safe(GetNumGuildRanks, guildId) or 0) do
        names[i] = GM.Safe(GetFinalGuildRankName, guildId, i) or ("Rank " .. i)
    end
    return names
end

local function myRank(guildId)
    local index = GM.Safe(GetPlayerGuildMemberIndex, guildId)
    if not index then return 1 end
    local _, _, rank = GM.Safe(GetGuildMemberInfo, guildId, index)
    return rank or 1
end

-- Everything the inactive tab shows. rows are listed members, oldest first.
function Inactive.Report(guildId)
    local guild = GM.Guild(guildId)
    local settings = guild.inactive
    local now = GM.Now()
    local limit = (settings.days or 30) * 86400
    local warnWait = (settings.warnDays or 7) * 86400
    local report = { guildId = guildId, guild = guild, rows = {}, members = 0, warn = 0, warned = 0, remove = 0, away = 0 }
    local ranks = Inactive.RankNames(guildId)
    local mine = myRank(guildId)
    local me = string.lower(GM.Safe(GetDisplayName) or "")
    for key, untilTime in pairs(guild.away) do
        if untilTime < now then guild.away[key] = nil end
    end
    for i = 1, (GM.Safe(GetNumGuildMembers, guildId) or 0) do
        local name, _, rank, status, secs = GM.Safe(GetGuildMemberInfo, guildId, i)
        if name and name ~= "" then
            report.members = report.members + 1
            local key = string.lower(name)
            local offline = (status == PLAYER_STATUS_OFFLINE) and (secs or 0) or 0
            if offline < limit and guild.warned[key] then
                GM.Log(guild, name .. " logged in again after a warning")
                guild.warned[key] = nil
            end
            local protected = key == me or (rank or 1) <= mine or (settings.protectRank > 0 and (rank or 1) <= settings.protectRank)
                or guild.keep[key]
            if guild.away[key] and offline >= limit and not protected then report.away = report.away + 1 end
            if offline >= limit and not protected and not guild.away[key] then
                local row = { name = name, rank = rank, rankName = ranks[rank] or "?", days = math.floor(offline / 86400) }
                local warnedAt = guild.warned[key]
                if not settings.warn then
                    row.state = "remove"
                elseif not warnedAt then
                    row.state = "warn"
                elseif now >= warnedAt + warnWait then
                    row.state = "remove"
                    row.warnedAt = warnedAt
                else
                    row.state = "warned"
                    row.warnedAt = warnedAt
                    row.removeFrom = warnedAt + warnWait
                end
                report[row.state] = report[row.state] + 1
                report.rows[#report.rows + 1] = row
            end
        end
    end
    table.sort(report.rows, function(a, b)
        if a.days ~= b.days then return a.days > b.days end
        return string.lower(a.name) < string.lower(b.name)
    end)
    report.canRemove = GM.Can(guildId, GUILD_PERMISSION_REMOVE)
    return report
end

-- Members ready for an action: "warn" or "remove".
function Inactive.Ready(report, kind)
    local list = {}
    for _, row in ipairs(report.rows) do
        if row.state == kind then list[#list + 1] = row end
    end
    return list
end

-- Removing everyone at once is refused past this many, in case the roster read was wrong.
function Inactive.RemoveLimit(report)
    return math.max(5, math.floor(report.members / 4))
end

function Inactive.WarningText(guild, days)
    local settings = guild.inactive
    local subject = (guild.name or "Guild") .. ": are you still with us?"
    local body = "Hi! You haven't logged in for " .. days .. " days. "
        .. (settings.warnDays and settings.warnDays > 0 and ("Log in within " .. settings.warnDays .. " days to keep your place in ") or "Log in soon to keep your place in ")
        .. (guild.name or "the guild") .. ". If you're taking a break, reply and we'll mark you as away. We'd love to see you back!"
    return subject, body
end

local function finish()
    local done = job
    job = nil
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_REMOVED)
    if done and done.callback then pcall(done.callback, done.done, done.failed, done.stopped) end
end

local step

local function nextMember(gap)
    if not job then return end
    job.index = job.index + 1
    if job.index > #job.list then finish() return end
    zo_callLater(step, gap or 0)
end

local function warnOne(row)
    local guild = GM.Guild(job.guildId)
    local subject, body = Inactive.WarningText(guild, row.days)
    local started = GM.Mail.Send(row.name, subject, body, function(ok, reason, busy)
        if not job then return end
        if ok then
            guild.warned[string.lower(row.name)] = GM.Now()
            GM.Log(guild, "warning sent to " .. row.name .. " (" .. row.days .. " days offline)")
            job.done = job.done + 1
        elseif busy and not row.retried then
            row.retried = true
            job.index = job.index - 1
        else
            GM.Log(guild, "couldn't warn " .. row.name .. ": " .. tostring(reason))
            job.failed = job.failed + 1
        end
        nextMember(WARN_GAP_MS)
    end)
    if not started then
        job.index = job.index - 1
        nextMember(WARN_GAP_MS)
    end
end

local function removeOne(row)
    local guild = GM.Guild(job.guildId)
    local guildId = job.guildId
    local thisIndex = job.index
    local function stillThere()
        return GM.Safe(GetGuildMemberIndexFromDisplayName, guildId, row.name) ~= nil
    end
    if not stillThere() then
        GM.Log(guild, row.name .. " had already left")
        return nextMember(0)
    end
    local checked = false
    local function check()
        if checked or not job or job.index ~= thisIndex then return end
        checked = true
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_REMOVED)
        if stillThere() then
            job.failed = job.failed + 1
            GM.Log(guild, "couldn't remove " .. row.name)
        else
            job.done = job.done + 1
            guild.warned[string.lower(row.name)] = nil
            GM.Log(guild, "removed " .. row.name .. " (" .. row.days .. " days offline)")
        end
        nextMember(REMOVE_GAP_MS)
    end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_REMOVED, function(_, removedGuildId, name)
        if removedGuildId == guildId and string.lower(name or "") == string.lower(row.name) then zo_callLater(check, 200) end
    end)
    if not pcall(GuildRemove, guildId, row.name) then
        checked = true
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_REMOVED)
        job.failed = job.failed + 1
        GM.Log(guild, "the game refused to remove " .. row.name)
        return nextMember(REMOVE_GAP_MS)
    end
    zo_callLater(check, REMOVE_CHECK_MS)
end

step = function()
    if not job then return end
    local row = job.list[job.index]
    if job.kind == "warn" then warnOne(row) else removeOne(row) end
end

function Inactive.Busy()
    return job ~= nil
end

function Inactive.Progress()
    if not job then return "" end
    return (job.kind == "warn" and "warning " or "removing ") .. math.min(job.index, #job.list) .. " of " .. #job.list
end

function Inactive.Stop()
    if job then
        job.stopped = true
        job.list = {}
        finish()
    end
end

-- Warns or removes the listed members one at a time. callback(done, failed, stopped). Returns ok, message.
function Inactive.Run(guildId, kind, list, callback)
    if job then return false, "already busy: " .. Inactive.Progress() end
    if #list == 0 then return false, "nobody to " .. kind .. "." end
    if kind == "remove" and not GM.Can(guildId, GUILD_PERMISSION_REMOVE) then
        return false, "your rank can't remove members."
    end
    if kind == "warn" and GM.Mail.Busy() then return false, "a mail is still being sent, try again in a moment." end
    job = { guildId = guildId, kind = kind, list = list, index = 0, done = 0, failed = 0, callback = callback }
    nextMember(0)
    return true
end

-- Everyone ready of one kind, with the safety limit for removals.
function Inactive.RunAll(guildId, kind, callback)
    local report = Inactive.Report(guildId)
    local list = Inactive.Ready(report, kind)
    if kind == "remove" and #list > Inactive.RemoveLimit(report) then
        return false, #list .. " members would be removed, more than a quarter of the guild. Check the list and remove them one at a time if it's right."
    end
    return Inactive.Run(guildId, kind, list, callback)
end

-- Marks a member away for some days (or clears it with days = 0).
function Inactive.SetAway(guildId, name, days)
    local guild = GM.Guild(guildId)
    local key = string.lower(name)
    if days and days > 0 then
        guild.away[key] = GM.Now() + days * 86400
        guild.warned[key] = nil
        GM.Log(guild, name .. " marked away for " .. days .. " days")
    else
        guild.away[key] = nil
        GM.Log(guild, name .. " no longer marked away")
    end
end
