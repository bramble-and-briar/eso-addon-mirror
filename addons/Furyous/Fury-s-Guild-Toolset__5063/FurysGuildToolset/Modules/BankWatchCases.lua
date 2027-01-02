-- Bank watch, one case: what they took and brought back, the notes, mails and actions on it. See BankWatch.lua.

local GT = FurysGuildToolset
local U = GT.Util
local A = GT.Actions
local BankWatch = GT:GetModule("bank")
local I = BankWatch.inner
local SEVERITY_NONE, SEVERITY_WARN, SEVERITY_DEMOTE = I.SEVERITY_NONE, I.SEVERITY_WARN, I.SEVERITY_DEMOTE
local SEVERITY_KICK, FormatAmount, ItemName = I.SEVERITY_KICK, I.FormatAmount, I.ItemName

local SETTLE_MS = 10000       -- no bank entry for this long = the batch has been read
local SETTLE_MAX_MS = 60000   -- a busy bank doesn't hold the note and the mail back longer

local SEVERITY_LABEL = {
    [SEVERITY_NONE] = GetString(SI_FURYSGUILDTOOLSET_OK),
    [SEVERITY_WARN] = GetString(SI_FURYSGUILDTOOLSET_WARN),
    [SEVERITY_DEMOTE] = GetString(SI_FURYSGUILDTOOLSET_DEMOTE),
    [SEVERITY_KICK] = GetString(SI_FURYSGUILDTOOLSET_KICK),
}
local STATUS_LABEL = {
    open = GetString(SI_FURYSGUILDTOOLSET_OPEN),
    warned = GetString(SI_FURYSGUILDTOOLSET_WARNED),
    demoted = GetString(SI_FURYSGUILDTOOLSET_DEMOTED_2),
    kicked = GetString(SI_FURYSGUILDTOOLSET_KICKED_3),
    rankset = GetString(SI_FURYSGUILDTOOLSET_RANK_SET),
    blacklisted = GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_2),
    dismissed = GetString(SI_FURYSGUILDTOOLSET_DISMISSED),
    returned = GetString(SI_FURYSGUILDTOOLSET_UNDER_LIMITS_AFTER_RETURNS),
}

-- The withdrawals counted in the case total (same window as OnHistoryEvent), oldest first.
function BankWatch:GetCaseWithdrawals(case)
    local entries = self.sv.ledger[case.guildId] and self.sv.ledger[case.guildId][case.name] or {}
    local list = {}
    for _, entry in ipairs(entries) do
        if entry.kind == case.kind and self:InPeriod(entry.ts, case.lastTs, case.guildId) then
            local text
            if case.kind == "gold" then
                text = U.FormatGold(entry.n)
            else
                text = string.format("%dx %s", entry.qty or 1, entry.link and ItemName(entry.link) or "item")
            end
            list[#list + 1] = { ts = entry.ts, text = text }
        end
    end
    table.sort(list, function(a, b) return a.ts < b.ts end)
    return list
end

-- Which of the case's item withdrawals were put back by the same member (see OnItemDeposit). Stacks
-- put back whole don't count toward the total; partly used ones do. Also counts what was taken (stacks
-- and items).
function BankWatch:GetCaseReturns(case)
    local out = { whole = 0, partial = 0, lines = {}, stacks = 0, items = 0 }
    if case.kind ~= "items" then return out end
    local entries = self.sv.ledger[case.guildId] and self.sv.ledger[case.guildId][case.name] or {}
    for _, entry in ipairs(entries) do
        local inCase = entry.kind == "items" and entry.ts <= case.lastTs
            and (entry.ts >= case.firstTs or self:InPeriod(entry.ts, case.firstTs, case.guildId))
        if inCase then
            out.stacks = out.stacks + 1
            out.items = out.items + (entry.qty or 1)
        end
        if inCase and (entry.ret or 0) > 0 then
            local taken, name = entry.qty or 1, entry.link and ItemName(entry.link) or "item"
            if entry.ret >= taken then
                out.whole = out.whole + 1
                out.lines[#out.lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_X_PUT_BACK_WHOLE_AFTER), taken, name,
                    U.FormatDuration(entry.retTs - entry.ts))
            else
                out.partial = out.partial + 1
                out.lines[#out.lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_OF_X_PUT_BACK_USED_OR), entry.ret, taken, name,
                    taken - entry.ret)
            end
        end
    end
    if out.stacks > 0 then
        case.taken = { stacks = out.stacks, items = out.items, whole = out.whole, partial = out.partial }
    elseif case.taken then
        out.stacks, out.items, out.whole, out.partial = case.taken.stacks, case.taken.items, case.taken.whole, case.taken.partial
    else
        -- Flagged before 0.4.20 and no longer in the ledger: items from the case's own list.
        for _, count in pairs(case.items or {}) do out.items = out.items + count end
        out.stacks = (case.unit == "stacks") and case.total or nil
    end
    return out
end

function BankWatch:MaybeAutoDemote(case)
    local sv, g = self.sv, self:G(case.guildId)
    if not g.autoDemote or self.rebuilding then return end
    if case.status ~= "open" or case.severity < SEVERITY_DEMOTE then return end
    -- Already auto-demoted for these withdrawals: an escalation to kick waits for your click.
    if case.autoDemoted then return end
    if case.lastTs < (g.autoDemoteSince or 0) then return end
    local log = GT.AutoLog
    if (self.autoDemotedThisSession or 0) >= (sv.autoDemoteMaxPerSession or 5) then
        if not self.capWarned then
            self.capWarned = true
            log:RecordCapReached(sv.autoDemoteMaxPerSession or 5)
        end
        return
    end
    local ok, result, newRankIndex, oldRankName = A.DemoteNow(case.guildId, case.name, g.demoteToRank)
    if not ok then
        if case.autoSkipReason ~= result then
            case.autoSkipReason = result
            log:RecordSkipped(case.guildId, case.name, result, FormatAmount(case.kind, case.total, case.unit), self:DemoteRule(case))
        end
        return
    end
    self.autoDemotedThisSession = (self.autoDemotedThisSession or 0) + 1
    case.rankSetTo, case.autoDemoted, case.mailPending, case.rankState = result, true, true, "pending"
    self:CloseCase(case, "demoted")
    local info = self:CaseNumbers(case)
    info.guildId, info.name, info.rule = case.guildId, case.name, self:DemoteRule(case)
    info.fromRank, info.toRank, info.toRankIndex = oldRankName, result, newRankIndex
    info.mail = g.autoDemoteMail and "queued" or "off"
    self:StartWaiting(log:RecordDemotion(info))
    -- Ask the game to write the saved file soon. After a crash the old file knew nothing of this
    -- demotion, and the next login demoted one more rank.
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
end

function BankWatch:CaseNumbers(case)
    local back = self:GetCaseReturns(case)
    local counted = string.format("%d/%d/%d/%d", case.total, back.items or 0, back.whole or 0, back.partial or 0)
    return { counted = counted, amount = FormatAmount(case.kind, case.total, case.unit),
        firstTs = case.firstTs, lastTs = case.lastTs, withdrawals = self:GetCaseWithdrawals(case) }
end

-- After a login the game can hand over the rest of the bank history many minutes later. The numbers
-- in the Auto log, and the addon's own line in the guild note, then follow. A line you changed stays.
function BankWatch:RefreshDemotionsSoon()
    if self.refreshWaits then return end
    self.refreshWaits = true
    zo_callLater(function() self:RefreshDemotions() end, SETTLE_MS)
end

function BankWatch:RefreshDemotions()
    self.refreshWaits = false
    if GetGameTimeMilliseconds() - (self.lastEntryMs or 0) < SETTLE_MS / 2 then
        self:RefreshDemotionsSoon()
        return
    end
    local since = GetTimeStamp() - 86400
    for _, entry in ipairs(GT.AutoLog.sv.entries) do
        local done = entry.kind == "demote" and entry.rankState == "confirmed" and not entry.unfinished
        local case = done and entry.lastTs >= since and self:CaseOf(entry)
        if case then self:RefreshDemotion(case, entry) end
    end
end

function BankWatch:RefreshDemotion(case, entry)
    local numbers = self:CaseNumbers(case)
    if numbers.counted == entry.counted then return end
    GT.AutoLog:SetNumbers(entry, numbers)
    if entry.note ~= "added" or case.status ~= "demoted" then return end
    local line = self:GetNoteLine(case)
    if A.ReplaceNoteLine(case.guildId, case.name, entry.noteLine, line) then
        entry.noteLine = line
        U.Tell("auto", "minor", GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_ADDED_2), line)
    end
end

-- The alert an auto-demote entry belongs to. Looked up each time: a rescan makes new alerts.
function BankWatch:CaseOf(entry)
    for _, case in ipairs(self.sv.cases) do
        if case.autoDemoted and case.guildId == entry.g and case.name == entry.who
            and (case.firstTs or case.lastTs) <= entry.lastTs and case.lastTs >= entry.lastTs then
            return case
        end
    end
end

-- rankState: "pending", "confirmed", "failed" or "byhand" (it failed, then someone did it by hand).
function BankWatch:SetRankState(entry, rankState)
    local case = self:CaseOf(entry)
    if not case then return end
    case.rankState = rankState
    if rankState == "byhand" and case.status == "open" then self:CloseCase(case, "demoted") end
end

-- Missed bank history comes in as one batch, read entry by entry, and the demotion happens in the
-- middle of it. The note, the mail and the announcement wait until the batch has been read.
function BankWatch:StartWaiting(entry)
    local case = self:CaseOf(entry)
    if case then case.mailSending = entry.mail == "queued" or nil end
    entry.settling = true
    self.lastEntryMs = GetGameTimeMilliseconds()
    self:WaitForEntries(entry, self.lastEntryMs + SETTLE_MAX_MS)
end

function BankWatch:WaitForEntries(entry, latestMs)
    local wait = math.min(self.lastEntryMs + SETTLE_MS, latestMs) - GetGameTimeMilliseconds()
    if wait > 0 then
        zo_callLater(function() self:WaitForEntries(entry, latestMs) end, wait)
        return
    end
    entry.settling = nil
    self:FinishDemotion(entry)
end

-- Runs once, when the rank is confirmed and the bank entries have stopped coming in.
function BankWatch:FinishDemotion(entry)
    if not entry.unfinished or entry.settling or entry.rankState ~= "confirmed" then return end
    entry.unfinished = nil
    local case, g = self:CaseOf(entry), self:G(entry.g)
    if case then GT.AutoLog:SetNumbers(entry, self:CaseNumbers(case)) end
    GT.AutoLog:AnnounceDemotion(entry)
    if case and g.autoDemoteNote then self:AutoNote(case, entry) end
    if case and entry.mail == "queued" then
        self:AutoSendDemotionMail(case, entry)
    elseif entry.mail == "queued" then
        GT.AutoLog:MailResult(entry, false, "the bank alert was removed")
    end
    GetAddOnManager():RequestAddOnSavedVariablesPrioritySave(GT.name)
end

-- The game didn't change the rank, also not the second time: no note and no mail, and the alert is
-- open again.
function BankWatch:DemotionFailed(entry)
    entry.unfinished = nil
    if entry.mail == "queued" then
        entry.mail, entry.mailReason, entry.mailTs = "failed", "they were not demoted", GetTimeStamp()
    end
    local case = self:CaseOf(entry)
    if not case then return end
    GT.AutoLog:SetNumbers(entry, self:CaseNumbers(case))
    case.rankState, case.mailSending = "failed", nil
    if case.status == "demoted" then
        case.status, case.closedAt, case.seen = "open", nil, nil
    end
end

-- After an auto-demote: why, as one line at the end of their guild note (same line as the
-- Note button). Whether it was added is shown in chat and kept in the Auto tab.
function BankWatch:AutoNote(case, entry)
    local line = self:GetNoteLine(case)
    local ok, reason = A.AppendNoteNow(case.guildId, case.name, line)
    entry.note = ok and "added" or reason
    entry.noteLine = line
    if ok then
        case.notedAt = GetTimeStamp()
        U.Tell("auto", "minor", GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_ADDED_2), line)
    else
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_NOT_ADDED_THE_NOTE), reason)
    end
end

-- Sends the demotion mail without opening the mail window. Sent/failed is reported only
-- from the server's answer. If it fails, the alert keeps its Send mail button.
function BankWatch:AutoSendDemotionMail(case, entry)
    case.mailSending = true
    A.SendMailNow(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_DEMOTED), self:BuildMessage(case, self:G(case.guildId).demoteText),
        function(ok, reason)
        case = self:CaseOf(entry) or case
        case.mailSending = nil
        if ok then
            case.mailPending = nil
            case.mailSentAt = GetTimeStamp()
        end
        GT.AutoLog:MailResult(entry, ok, reason)
        GT.Report:RefreshIfShown()
    end)
end

function BankWatch:ShowLoginSummary()
    for _, case in ipairs(self.sv.cases) do
        if case.status == "open" and case.createdAt >= self.sessionStart then self:MaybeAutoDemote(case) end
    end
    local newCases, openCases = {}, 0
    for _, case in ipairs(self.sv.cases) do
        -- The login line counts only alerts you haven't seen yet.
        if case.status == "open" and not case.seen and GT:IsAlertGuild(case.guildId) then
            openCases = openCases + 1
            if case.createdAt >= self.sessionStart or case.escalated then
                newCases[#newCases + 1] = case
            end
        end
    end
    if openCases == 0 then return end

    table.sort(newCases, function(a, b) return a.severity > b.severity end)
    if #newCases > 0 then
        U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_BANK_NEW_SINCE_YOUR_LAST), #newCases), { tab = "bank", level = "bad" })
        for i = 1, math.min(5, #newCases) do
            local case = newCases[i]
            U.Print(GetString(SI_FURYSGUILDTOOLSET_TOOK_FROM), SEVERITY_LABEL[case.severity], case.name,
                FormatAmount(case.kind, case.total, case.unit), case.guildName)
        end
        if #newCases > 5 then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_TYPE_FGT_BANK_TO), #newCases - 5)
        end
        if self.sv.openWindowOnLogin then GT.Report:Show("bank") end
    else
        U.Print(GetString(openCases == 1 and SI_FURYSGUILDTOOLSET_GUILD_BANK_YOU_HAVEN_T_LOOKED_1_ALERT
                or SI_FURYSGUILDTOOLSET_GUILD_BANK_YOU_HAVEN_T_LOOKED_N_ALERTS),
            openCases)
    end
end

-- /gt status: shows the biggest withdrawers so it's clear why something did or didn't alert.

function BankWatch:PrintStatus()
    local log = GT:GetModule("log")
    local entries = log and log.entries or {}
    U.Print(GetString(SI_FURYSGUILDTOOLSET_BANK_ALERTS_EACH_GUILD_HAS_ITS))

    -- Item withdrawals per guild and member, oldest first.
    local byMember = {}
    local totalWithdrawals = {}
    for _, e in ipairs(entries) do
        if e.t == "item_out" and e.who then
            local key = tostring(e.g) .. "\t" .. e.who
            byMember[key] = byMember[key] or { g = e.g, who = e.who, list = {} }
            table.insert(byMember[key].list, e)
            totalWithdrawals[e.g] = (totalWithdrawals[e.g] or 0) + 1
        end
    end

    local best = {}  -- [guildId] = list of { who, peak }
    for _, m in pairs(byMember) do
        table.sort(m.list, function(a, b) return a.ts < b.ts end)
        local stacks = self:G(m.g).countMode == "withdrawals"
        local peak, sum, first = 0, 0, 1
        for _, e in ipairs(m.list) do
            sum = sum + (stacks and 1 or (e.qty or 1))
            while not self:InPeriod(m.list[first].ts, e.ts, m.g) do
                sum = sum - (stacks and 1 or (m.list[first].qty or 1))
                first = first + 1
            end
            peak = math.max(peak, sum)
        end
        best[m.g] = best[m.g] or {}
        table.insert(best[m.g], { who = m.who, peak = peak })
    end

    for _, guildId in ipairs(U.GetGuildIds()) do
        local list = best[guildId] or {}
        table.sort(list, function(a, b) return a.peak > b.peak end)
        local g = self:G(guildId)
        local top = {}
        for i = 1, math.min(3, #list) do
            local excluded = U.IsExcluded(guildId, list[i].who, g)
            top[#top + 1] = string.format("%s %d%s", list[i].who, list[i].peak, excluded and (GetString(SI_FURYSGUILDTOOLSET_IGNORED))
                or "")
        end
        if GT:IsAlertGuild(guildId) then
            local namesSuffix = ""
            if g.excludeNames ~= "" then namesSuffix = GetString(SI_FURYSGUILDTOOLSET_PLUS_YOUR_NAME_LIST) end
            U.Print(GetString(SI_FURYSGUILDTOOLSET_IGNORING_RANKS), U.GuildName(guildId), self:DescribeLimits(guildId),
                self:IgnoredRankNames(guildId, g), namesSuffix)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_ALERTS_OFF), U.GuildName(guildId))
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_WITHDRAWALS_LOGGED_MOST), totalWithdrawals[guildId] or 0,
            self:PeriodLabel(guildId), #top > 0 and table.concat(top, ", ") or GetString(SI_FURYSGUILDTOOLSET_NONE))
    end
end

-- Actions

function BankWatch:CloseCase(case, status)
    case.status = status
    case.closedAt = GetTimeStamp()
    case.escalated = nil
    GT.Report:RefreshIfShown()
end

-- Bank rules for the warning: the setting if filled in, otherwise the Crier message
-- that holds the bank rules ("Guild Bank 101..."), otherwise nothing.
function BankWatch:GetBankRules(guildId)
    local rulesText = self:G(guildId).rulesText
    if rulesText and zo_strtrim(rulesText) ~= "" then return zo_strtrim(rulesText) end
    local crier = GT.Crier
    local msgs = (crier.sv and crier.sv.messages) or GT.CrierMessages
    for _, m in ipairs(msgs) do
        if m.text:find("Bank 101", 1, true) then return m.text end
    end
    for _, m in ipairs(msgs) do
        if m.text:lower():find("bank", 1, true) and m.text:lower():find("take", 1, true) then
            return m.text
        end
    end
    return ""
end

-- "November 15" (or "November 14-15" when the withdrawals span two days).
local function OffenseDate(case)
    local function Day(ts) return (os.date("%B %d", ts):gsub(" 0", " ")) end
    local first, last = Day(case.firstTs or case.lastTs), Day(case.lastTs)
    if first == last then return last end
    if os.date("%B", case.firstTs) == os.date("%B", case.lastTs) then
        return first .. "-" .. tonumber(os.date("%d", case.lastTs))
    end
    return first .. " - " .. last
end

-- "on November 15" per day, or "in 24h" for a rolling window.
function BankWatch:PeriodText(case)
    local g = self:G(case.guildId)
    if g.windowMode == "day" then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ON_DATE), OffenseDate(case))
    end
    return string.format(GetString(SI_FURYSGUILDTOOLSET_IN_HOURS), g.windowHours)
end

local MAIL_MAX = 700  -- ESO's mail body limit

-- Fills a warning/demotion template for a case.
function BankWatch:BuildMessage(case, template)
    -- string.gsub instead of zo_strformat so the rules text is inserted exactly as written.
    local values = { case.name, FormatAmount(case.kind, case.total, case.unit), case.guildName,
        tostring(self:G(case.guildId).windowHours), OffenseDate(case), self:GetBankRules(case.guildId) }
    local body = template:gsub("<<(%d)>>", function(n) return values[tonumber(n)] or "" end)
    body = zo_strtrim(body)
    if #body > MAIL_MAX then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NOTE_THIS_MESSAGE_IS_CHARACTERS_ESO), #body, MAIL_MAX)
    end
    return body
end

local DEMOTE_MAIL_NOTE = GetString(SI_FURYSGUILDTOOLSET_A_MAIL_EXPLAINING_WHY_WILL_OPEN)

-- After a confirmed demotion, open the demotion mail (you press Send).
function BankWatch:MailDemotion(case)
    A.Warn(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_DEMOTED), self:BuildMessage(case, self:G(case.guildId).demoteText), "mail")
end

-- method: "whisper" or "mail"; nil uses the "Warn by" setting.
function BankWatch:WarnCase(case, method)
    local g = self:G(case.guildId)
    local body = self:BuildMessage(case, g.warnText)
    A.Warn(case.name, GetString(SI_FURYSGUILDTOOLSET_OUT_BANK_WITHDRAWALS), body, method or g.warnMethod)
    self:CloseCase(case, "warned")
end

function BankWatch:BlacklistNote(case)
    return zo_strformat("FGMT: took <<1>> from the bank on <<2>>", FormatAmount(case.kind, case.total, case.unit),
        U.FormatDate(case.lastTs))
end

-- One short line for the member's guild note, for example
-- "Bank Nov 18: took 41 stacks (157 items), back 0 whole/0 partly. Demoted."
local NOTE_STATUS = { warned = "Warned", demoted = "Demoted", rankset = "Rank changed", kicked = "Kicked",
    blacklisted = "Blacklisted", returned = "Under limits after returns" }
function BankWatch:GetNoteLine(case)
    local day = (os.date("%b %d", case.lastTs):gsub(" 0", " "))
    local text
    if case.kind == "gold" then
        -- check-ok number-marks: the guild note is one English sentence
        text = string.format("Bank %s: took %s gold", day, ZO_CommaDelimitNumber(case.total))
    else
        local r = self:GetCaseReturns(case)
        local taken = r.stacks and string.format("%d stacks (%d items)", r.stacks, r.items) or string.format("%d items", r.items)
        text = string.format("Bank %s: took %s, put back %d whole/%d partly", day, taken, r.whole, r.partial)
    end
    local status = NOTE_STATUS[case.status]
    if case.status == "demoted" and case.autoDemoted and case.rankState ~= "byhand" then
        local _, demoteAt = self:GetThresholds(case.kind, case.guildId)
        -- check-ok number-marks: the guild note is one English sentence
        status = string.format("Auto-demoted (limit %s %s)", case.kind == "gold" and ZO_CommaDelimitNumber(demoteAt) .. " gold"
            or tostring(demoteAt),
            self:PeriodLabel(case.guildId, true))
    end
    return text .. (status and (". " .. status .. ".") or ".")
end

function BankWatch:GetCaseRow(case)
    local stillMember = U.IsPlayerInGuild(case.guildId) and U.IsMember(case.guildId, case.name)
    -- One row of columns, the same as the Members tab. The item list is in the hover and the export.
    local returns = self:GetCaseReturns(case)
    local took, stacks, back, partly
    if case.kind == "gold" then
        took, stacks, back, partly = U.FormatGold(case.total), "-", "-", "-"
    else
        took = LibFury.Num(returns.items or 0)
        stacks = returns.stacks and tostring(returns.stacks) or "-"
        back, partly = tostring(returns.whole), tostring(returns.partial)
    end
    local state
    if case.status == "rankset" and case.rankSetTo then
        state = string.format(GetString(SI_FURYSGUILDTOOLSET_SET_TO_RANK), case.rankSetTo)
    elseif case.status == "open" and case.rankState == "failed" then
        state = GetString(SI_FURYSGUILDTOOLSET_NOT_DEMOTED_BY_HAND)
    elseif case.status == "demoted" and case.rankState == "pending" then
        state = GetString(SI_FURYSGUILDTOOLSET_WAITING_SERVER)
    elseif case.status == "demoted" and case.autoDemoted then
        state = case.rankState == "byhand" and STATUS_LABEL.demoted
            or string.format(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_TO_RANK), case.rankSetTo or "?")
        if case.mailSending then state = state .. GetString(SI_FURYSGUILDTOOLSET_SENDING_MAIL)
        elseif case.mailPending then state = state .. GetString(SI_FURYSGUILDTOOLSET_MAIL_NOT_SENT)
        elseif case.mailSentAt then state = state .. GetString(SI_FURYSGUILDTOOLSET_MAIL_SENT_2) end
    else
        state = STATUS_LABEL[case.status] or case.status
    end
    if not stillMember then state = state .. GetString(SI_FURYSGUILDTOOLSET_LEFT_4) end
    -- The tab title counts "new" alerts (still open), so mark which ones they are.
    -- New = open and not looked at yet. Leaving the tab (or closing the window) marks them seen.
    local row = {
        cells = { self:IsNew(case) and (GetString(SI_FURYSGUILDTOOLSET_NEW)) or "", SEVERITY_LABEL[case.severity], case.name,
            case.guildName,
            took, stacks, back, partly, U.FormatAgo(case.lastTs), state },
        sortKeys = { [2] = case.severity, [9] = -(case.lastTs or 0) },
    }

    local lines = {
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_IN_3), case.name, case.guildName),
        string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_WHEN_FLAGGED_RANK), case.rankName or GetString(SI_FURYSGUILDTOOLSET_UNKNOWN)),
        string.format(GetString(SI_FURYSGUILDTOOLSET_FROM_TO), U.ShownDate(case.firstTs), U.ShownDate(case.lastTs)),
    }
    if case.kind == "items" then
        local items = {}
        for link, count in pairs(case.items) do items[#items + 1] = { link = link, count = count } end
        table.sort(items, function(a, b) return a.count > b.count end)
        for i = 1, math.min(12, #items) do
            lines[#lines + 1] = string.format("%dx %s", items[i].count, ItemName(items[i].link))
        end
        if #items > 12 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_KINDS), #items - 12)
        end
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_COUNTED_TOWARD_YOUR_LIMITS),
            FormatAmount(case.kind, case.total, case.unit))
        if returns.whole + returns.partial > 0 then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_PUT_BACK_WHOLE_NOT_COUNTED_PARTLY), returns.whole,
                returns.partial)
            for i = 1, math.min(10, #returns.lines) do lines[#lines + 1] = returns.lines[i] end
            if #returns.lines > 10 then
                lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), #returns.lines - 10)
            end
        end
    end

    row.tooltip = table.concat(lines, "\n")
    return GT.Report.AddMenu(row, self:CaseItems(case))
end

function BankWatch:KickCase(case, alsoBlacklist)
    A.Kick(case.guildId, case.name, alsoBlacklist, self:BlacklistNote(case), function() self:CloseCase(case, "kicked") end)
end

function BankWatch:BlacklistCase(case)
    A.ConfirmBlacklist(case.guildId, case.name, self:BlacklistNote(case), function() self:CloseCase(case, "blacklisted") end)
end

-- Everything you can do about a bank alert, for its right-click menu (Whisper first).
-- Nothing that changes the guild runs without its confirm window, and nothing is sent
-- until you press Enter or Send.
function BankWatch:CaseItems(case)
    local g = self:G(case.guildId)
    local stillMember = U.IsPlayerInGuild(case.guildId) and U.IsMember(case.guildId, case.name)
    local handled = case.status == "kicked" or case.status == "blacklisted"
    local items = GT.Report.ContactItems(case.name, { noRemove = true, guildId = case.guildId })
    local function Add(item) items[#items + 1] = item end
    if stillMember and not handled then
        if case.mailPending and not case.mailSending then
            Add({ label = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL), fn = function()
                case.mailPending = nil
                self:MailDemotion(case)
                GT.Report:RefreshIfShown()
            end })
        end
        -- Both ways to warn; the one picked under "Warn by" in settings comes first.
        for _, method in ipairs(g.warnMethod == "mail" and { "mail", "whisper" } or { "whisper", "mail" }) do
            Add({ label = GetString(method == "mail" and SI_FURYSGUILDTOOLSET_WARN_BY_MAIL or SI_FURYSGUILDTOOLSET_WARN_BY_WHISPER),
                fn = function() self:WarnCase(case, method) end })
        end
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_ASKS_FIRST), fn = function()
            A.Demote(case.guildId, case.name, g.demoteToRank, function()
                self:CloseCase(case, "demoted")
                self:MailDemotion(case)
            end, DEMOTE_MAIL_NOTE)
        end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_SET_RANK), submenu = function()
            return A.RankEntries(case.guildId, case.name, function(rankName, lowered)
                case.rankSetTo = rankName
                self:CloseCase(case, "rankset")
                if lowered then self:MailDemotion(case) end
            end, DEMOTE_MAIL_NOTE)
        end })
        Add({ label = GetString(case.notedAt and SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE_AGAIN_ASKS_FIRST
                or SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE_ASKS_FIRST),
            fn = function()
            A.AppendNote(case.guildId, case.name, self:GetNoteLine(case), function()
                case.notedAt = GetTimeStamp()
                GT.Report:RefreshIfShown()
            end)
        end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_ASKS_FIRST), fn = function() self:KickCase(case, false) end })
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST), fn = function() self:KickCase(case, true) end })
    elseif not handled then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST_ASKS_FIRST),
            tip = GetString(SI_FURYSGUILDTOOLSET_THEY_ARE_NOT_IN_THE_GUILD), fn = function() self:BlacklistCase(case) end })
    end
    if self:IsNew(case) then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_MARK_SEEN), fn = function() case.seen = true; GT.Report:RefreshIfShown() end })
    end
    if case.status == "open" then
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_DISMISS_ALERT), fn = function() self:CloseCase(case, "dismissed") end })
    else
        Add({ label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_LIST), fn = function()
            for i, c in ipairs(self.sv.cases) do
                if c == case then table.remove(self.sv.cases, i) break end
            end
            GT.Report:RefreshIfShown()
        end })
    end
    return items
end

-- "stacks per day: warn 6, demote 15, kick off" for one guild.
function BankWatch:DescribeLimits(guildId)
    local g = self:G(guildId)
    local function At(n) return n > 0 and tostring(n) or GetString(SI_FURYSGUILDTOOLSET_OFF_2) end
    return string.format(GetString(g.countMode == "withdrawals" and SI_FURYSGUILDTOOLSET_STACKS_PERIOD_WARN_DEMOTE_KICK
        or SI_FURYSGUILDTOOLSET_ITEMS_PERIOD_WARN_DEMOTE_KICK),
        self:PeriodLabel(guildId), At(g.warnAt), At(g.demoteAt), At(g.kickAt))
end
