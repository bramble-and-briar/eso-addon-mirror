-- Guild Dues: the officer's side. Who has paid (the guild bank's gold history, plus paid bills),
-- and the rank changes that follow: members at the unpaid rank who have paid move up to the paid
-- (trader) rank; members at the paid rank move down only once their bill is past its days to pay
-- or sent back (or, with bills off, that many days after the due day).
-- Only members at exactly those two ranks are ever touched, never anyone else.

local DU = ESOC_GuildDues
local Ranks = {}
DU.Ranks = Ranks

local EVENT_NAME = "ESOCGuildDuesRanks"
local STEP_TIMEOUT_MS = 5000
local GAP_MS = 1200
local AUTO_EVERY_MS = 60 * 60 * 1000

local job -- the rank changes being made: { guildId, list, index, steps, callback, done, failed }

function Ranks.RankNames(guildId)
    local names = {}
    for i = 1, (DU.Safe(GetNumGuildRanks, guildId) or 0) do
        names[i] = DU.Safe(GetFinalGuildRankName, guildId, i) or ("Rank " .. i)
    end
    return names
end

local function myRank(guildId)
    local index = DU.Safe(GetPlayerGuildMemberIndex, guildId)
    if not index then return 1 end
    local _, _, rank = DU.Safe(GetGuildMemberInfo, guildId, index)
    return rank or 1
end

local function memberRank(guildId, name)
    local index = DU.Safe(GetGuildMemberIndexFromDisplayName, guildId, name)
    if not index then return nil end
    local _, _, rank = DU.Safe(GetGuildMemberInfo, guildId, index)
    return rank
end

-- Everything the officer screen shows for one guild.
function Ranks.Report(guildId)
    local guild = DU.Guild(guildId)
    local amount, period, _, dueDays, options = DU.Rules.For(guildId)
    local report = { guildId = guildId, guild = guild, amount = amount, period = period, dueDays = dueDays, options = options,
        rows = {}, changes = {}, others = {},
        paid = 0, due = 0, late = 0, unpaid = 0, ups = 0, downs = 0, atPaidRank = 0, unbilled = 0 }
    if not amount then
        report.problem = "No dues are set for this guild. Put a dues line in About Us, or set them on the Settings page."
        return report
    end
    local number = DU.Rules.Current(period)
    local officer = guild.officer
    report.dueTime = DU.Rules.DueTime(period, number, dueDays)
    report.counted = { paid = 0, due = 0, late = 0, unpaid = 0 }
    report.canRead = DU.History.Counted(guildId)
    -- With bills off and no bank history, nothing shows who paid
    local blind = not report.canRead and not officer.billsOn
    if blind then
        report.problem = "Your rank can't see the guild bank's gold, and bills are off, so there's no way to see who paid. No ranks will be changed."
    elseif not report.canRead then
        report.warning = "Your rank can't see the guild bank's gold, so guild bank payments don't show. Everyone who hasn't paid a bill gets one."
    end
    local lateLimit = report.dueTime + (officer.billDays or 3) * 86400
    local states, totals, others = DU.Ledger.FromDeposits(guild, period, amount, options)
    -- Deposits this period that weren't dues amounts (raffle tickets, donations), newest first
    -- (counted the way dues are: a deposit in the last day of a week is for the next one)
    local early = DU.Ledger.EARLY_SECONDS[period] or 0
    for _, d in ipairs(others) do
        if DU.Rules.Period(period, d.t + early) >= number then report.others[#report.others + 1] = d end
    end
    table.sort(report.others, function(a, b) return a.t > b.t end)
    local ranks = Ranks.RankNames(guildId)
    local mine = myRank(guildId)
    local useRanks = officer.paidRank > 0 and officer.unpaidRank > 0 and officer.paidRank ~= officer.unpaidRank
    local canUp = DU.Safe(DoesPlayerHaveGuildPermission, guildId, GUILD_PERMISSION_PROMOTE) == true
    local canDown = DU.Safe(DoesPlayerHaveGuildPermission, guildId, GUILD_PERMISSION_DEMOTE) == true
    for i = 1, (DU.Safe(GetNumGuildMembers, guildId) or 0) do
        local name, _, rank = DU.Safe(GetGuildMemberInfo, guildId, i)
        if name and name ~= "" then
            local key = string.lower(name)
            local state = states[key] or {}
            local bill = DU.Bills.For(guild, name, number)
            local row = {
                name = name, rank = rank, rankName = ranks[rank] or "?", state = state, total = totals[key] or 0,
                bill = bill, billStatus = DU.Bills.Status(guild, bill),
                exempt = guild.exempt[key] == true,
            }
            -- paid; due (before the due day); late (past it, bill not yet past its days); unpaid (move down)
            row.status = DU.Ledger.Status(state, period, report.dueTime)
            if row.status == "late" then
                if row.billStatus == "returned" or row.billStatus == "overdue" then
                    row.status = "unpaid"
                elseif not bill and not officer.billsOn and DU.Now() > lateLimit then
                    row.status = "unpaid"
                elseif not bill and officer.billsOn and key ~= string.lower(DU.Safe(GetDisplayName) or "") then
                    row.unbilled = true
                end
            end
            if row.exempt then row.status = "paid" row.unbilled = nil end
            report.counted[row.status] = report.counted[row.status] + 1
            if row.unbilled then report.unbilled = report.unbilled + 1 end
            if rank == officer.paidRank then report.atPaidRank = report.atPaidRank + 1 end
            if useRanks and not blind and rank and rank > mine then
                if rank == officer.unpaidRank and row.status == "paid" and officer.paidRank > mine then
                    row.target = officer.paidRank
                elseif rank == officer.paidRank and row.status == "unpaid" and officer.unpaidRank > mine then
                    row.target = officer.unpaidRank
                end
                if row.target then
                    row.up = row.target < rank
                    if (row.up and canUp) or (not row.up and canDown) then
                        report.changes[#report.changes + 1] = row
                        if row.up then report.ups = report.ups + 1 else report.downs = report.downs + 1 end
                    else
                        row.noRights = true
                    end
                end
            end
            report.rows[#report.rows + 1] = row
        end
    end
    table.sort(report.rows, function(a, b) return string.lower(a.name) < string.lower(b.name) end)
    -- Moves up first, so paid members get trader access before anyone loses it
    table.sort(report.changes, function(a, b)
        if a.up ~= b.up then return a.up end
        return string.lower(a.name) < string.lower(b.name)
    end)
    report.paid, report.late, report.unpaid = report.counted.paid, report.counted.late, report.counted.unpaid
    report.waitingCount = report.counted.due
    if report.unbilled > 0 then
        report.waiting = report.unbilled .. " member" .. (report.unbilled == 1 and " hasn't" or "s haven't")
            .. " paid and still need a bill. Nobody is moved down until their bill has had " .. (officer.billDays or 3) .. " days."
    end
    if not useRanks then
        report.rankProblem = "Pick the paid rank and the unpaid rank on the Settings page to get rank changes."
    end
    return report
end

-- Whether changing every rank at once looks safe. Stops a bad history read from demoting everyone.
function Ranks.Safe(report)
    if report.problem then return false, report.problem end
    if DU.History.Counted(report.guildId) and not DU.History.loaded[report.guildId] then
        return false, "the guild bank history hasn't been loaded this session yet"
    end
    local limit = math.max(3, math.floor(report.atPaidRank / 2))
    if report.downs > limit then
        return false, report.downs .. " members would move down, more than half the paid rank. Check the report and change them one at a time if it's right."
    end
    return true
end

local function stopListening()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_RANK_CHANGED)
end

local function finish()
    local done = job
    job = nil
    stopListening()
    if done and done.callback then pcall(done.callback, done.done, done.failed) end
end

local step

local function nextMember()
    if not job then return end
    job.index = job.index + 1
    job.steps = 0
    if job.index > #job.list then finish() return end
    zo_callLater(step, GAP_MS)
end

step = function()
    if not job then return end
    local row = job.list[job.index]
    local guild = DU.Guild(job.guildId)
    local rank = memberRank(job.guildId, row.name)
    if rank == nil then
        DU.Log(guild, row.name .. " is no longer in the guild")
        nextMember()
        return
    end
    if rank == row.target then
        job.done = job.done + 1
        local ranks = Ranks.RankNames(job.guildId)
        DU.Log(guild, row.name .. (row.up and " moved up to " or " moved down to ") .. (ranks[row.target] or "?")
            .. (row.up and " (paid)" or " (dues not paid)"))
        nextMember()
        return
    end
    job.steps = job.steps + 1
    if job.steps > 12 then
        job.failed = job.failed + 1
        DU.Log(guild, "couldn't change " .. row.name .. "'s rank")
        nextMember()
        return
    end
    local thisStep = job.steps
    local thisIndex = job.index
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_GUILD_MEMBER_RANK_CHANGED, function(_, guildId, name)
        if job and guildId == job.guildId and string.lower(name or "") == string.lower(row.name) then
            stopListening()
            zo_callLater(step, 300)
        end
    end)
    local ok = pcall(rank > row.target and GuildPromote or GuildDemote, job.guildId, row.name)
    if not ok then
        stopListening()
        job.failed = job.failed + 1
        DU.Log(guild, "the game refused to change " .. row.name .. "'s rank")
        nextMember()
        return
    end
    zo_callLater(function()
        -- No answer from the server: try reading the rank again once
        if job and job.index == thisIndex and job.steps == thisStep then
            stopListening()
            step()
        end
    end, STEP_TIMEOUT_MS)
end

function Ranks.Busy()
    return job ~= nil
end

-- Makes the listed rank changes one member at a time. callback(done, failed).
function Ranks.Apply(guildId, list, callback)
    if job then return false end
    if #list == 0 then
        if callback then callback(0, 0) end
        return true
    end
    job = { guildId = guildId, list = list, index = 0, steps = 0, done = 0, failed = 0, callback = callback }
    nextMember()
    return true
end

function Ranks.Stop()
    if job then
        job.list = {}
        finish()
    end
end

-- Loads the history, then makes every rank change if it looks safe. after() runs when finished.
function Ranks.ApplyAll(guildId, quiet, after)
    local name = DU.Safe(GetGuildName, guildId) or "guild"
    local function done(text)
        if text and not quiet then DU.Alert(name .. ": " .. text) end
        if after then after() end
    end
    local function load(callback)
        if DU.History.Counted(guildId) then DU.History.Load(guildId, callback) else callback(true) end
    end
    load(function(loaded, message)
        if not loaded then return done(message or "couldn't load the bank history") end
        local report = Ranks.Report(guildId)
        local safe, why = Ranks.Safe(report)
        if not safe then
            DU.Log(report.guild, "rank changes not made: " .. why)
            return done(why)
        end
        if #report.changes == 0 then return done("every rank is already right.") end
        local started = Ranks.Apply(guildId, report.changes, function(made, failed)
            DU.Alert(name .. ": " .. made .. " rank change" .. (made == 1 and "" or "s") .. " made"
                .. (failed > 0 and (", " .. failed .. " failed") or "") .. ". See the log.")
            if after then after() end
        end)
        if not started then done("rank changes are already being made, try again in a moment.") end
    end)
end

-- Officers who turned on automatic bills or rank changes: at login and every hour after, one guild at a time.
-- Bills go out first, so nobody is moved down before they've been billed.
function Ranks.AutoAll()
    local list = {}
    for _, guildId in ipairs(DU.MyGuilds()) do
        local officer = DU.Guild(guildId).officer
        if officer.on and (officer.auto or officer.autoBills) then list[#list + 1] = guildId end
    end
    local i = 0
    local function nextGuild()
        i = i + 1
        local guildId = list[i]
        if not guildId then return end
        local officer = DU.Guild(guildId).officer
        local function ranks()
            if officer.auto then Ranks.ApplyAll(guildId, true, nextGuild) else nextGuild() end
        end
        if officer.autoBills then
            local started = DU.Bills.SendAll(guildId, function(sent, failed, reason)
                if sent > 0 or failed > 0 then
                    DU.Alert((DU.Safe(GetGuildName, guildId) or "") .. ": " .. sent .. " bills sent" .. (failed > 0 and (", " .. failed .. " failed") or "") .. ".")
                end
                ranks()
            end)
            if not started then ranks() end
        else
            ranks()
        end
    end
    if not job and not DU.Bills.Busy() then nextGuild() end
    zo_callLater(Ranks.AutoAll, AUTO_EVERY_MS)
end

function Ranks.Install()
    -- Nothing to set up until an officer asks, kept for symmetry with Pay
end
