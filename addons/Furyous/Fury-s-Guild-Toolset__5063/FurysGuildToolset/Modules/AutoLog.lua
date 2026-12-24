-- Automatic actions: a record of everything the addon does by itself (auto-demote, the
-- automatic demotion mail, adding hoppers to the watchlist), with the reason behind each
-- one. Each action also shows a notice on screen and a breakdown in chat as it happens.
--
-- Nothing is assumed: a demotion is marked confirmed only when the server reports the new
-- rank (EVENT_GUILD_MEMBER_RANK_CHANGED, or the roster shows it), and a mail only when the
-- server answers EVENT_MAIL_SEND_SUCCESS (see Actions.SendMailNow).

local GT = FurysGuildToolset
local U = GT.Util

local AutoLog = GT:RegisterModule("auto", {})
GT.AutoLog = AutoLog

local MAX_ENTRIES = 500
local MAX_WITHDRAWALS_KEPT = 100     -- per demotion, in the saved log
local CHAT_WITHDRAWALS = 10          -- per demotion, in the chat breakdown
local RANK_CONFIRM_TIMEOUT_MS = 20000
local ALERT_MAX_LINES = 8            -- demotions listed in the alert window, newest first

AutoLog.defaults = {
    bigNotice = false,     -- large center-screen notice for demotions and mail results
    alertWindow = false,   -- alert window for auto-demotes that stays until you close it
    keepDays = 90,
    nextId = 1,
    entries = {},         -- newest last
}

function AutoLog:Initialize(sv)
    self.sv = sv
    self.pendingRank = {}   -- ["guildId:@name"] = entry waiting for the server
    -- A reload or logout stops anything that was still waiting.
    for _, e in ipairs(sv.entries) do
        if e.mail == "queued" then
            e.mail, e.mailReason = "failed", "interrupted by a reload or logout"
        end
    end
    -- 2026.12.13.26 (Albert, B1): a hopper put on the watchlist is already counted as new on the
    -- Bad Guys tab, so it never counts as new here too (older entries lose the mark once).
    for _, e in ipairs(sv.entries) do
        if e.kind == "watchlist" then e.new = nil end
    end
    self:Prune()   -- 2026.12.11.05: no tab of its own; History shows it as the Auto category
    self.alertEntries = {}
    -- Registering with the scene manager makes Esc close the alert and shows the mouse cursor.
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_AutoAlert, false)
    FurysGuildToolset_AutoAlert:SetHandler("OnHide", function()
        GT.Theme.HideTip()
        self.alertEntries = {}
    end)
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_AutoRank", EVENT_GUILD_MEMBER_RANK_CHANGED, function(_, guildId, displayName)
        local entry = self.pendingRank[tostring(guildId) .. ":" .. tostring(displayName)]
        if entry then self:CheckRank(entry) end
    end)
end

function AutoLog:OnPlayerActivated()
    -- A demotion still waiting when you reloaded: read the roster now that it's loaded.
    for _, e in ipairs(self.sv.entries) do
        if e.rankState == "pending" then self:CheckRank(e, true) end
    end
    local n = self:CountNew()
    if n > 0 then
        U.Tell("auto", "imp", GetString(n == 1 and SI_FURYSGUILDTOOLSET_N1_AUTOMATIC_ACTION_YOU_HAVEN_T_REVIEWED or SI_FURYSGUILDTOOLSET_N_AUTOMATIC_ACTIONS_YOU_HAVEN_T_REVIEWED), n)
    end
end

function AutoLog:Prune()
    local cutoff = GetTimeStamp() - self.sv.keepDays * 86400
    local entries = self.sv.entries
    for i = #entries, 1, -1 do
        if entries[i].ts < cutoff then table.remove(entries, i) end
    end
    while #entries > MAX_ENTRIES do table.remove(entries, 1) end
end

function AutoLog:Add(entry)
    entry.id = self.sv.nextId
    self.sv.nextId = self.sv.nextId + 1
    entry.ts = entry.ts or GetTimeStamp()
    entry.new = true
    table.insert(self.sv.entries, entry)
    while #self.sv.entries > MAX_ENTRIES do table.remove(self.sv.entries, 1) end
    GT.Report:RefreshIfShown()
    return entry
end

function AutoLog:CountNew()
    local n = 0
    for _, e in ipairs(self.sv.entries) do
        if e.new then n = n + 1 end
    end
    return n
end

-- Notices -------------------------------------------------------------------

-- Large center-screen notice plus a note in the shared alert stack.
function AutoLog:Notice(title, subtitle, sound)
    local onScreen = U.OnScreen("auto")
    -- the big notice below plays the sound itself
    if onScreen and sound and not self.sv.bigNotice then PlaySound(sound) end
    if onScreen then GT.Theme.Note(title, "info") end
    if not self.sv.bigNotice then return end
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, sound)
    params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_DISPLAY_ANNOUNCEMENT)
    params:SetText(title, subtitle)
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
end

local function Time(ts)
    return GT.Theme.Time(ts)   -- 1.34.48: 12 or 24 hour clock, as set in Fury's Command Center
end

-- Alert window ----------------------------------------------------------------

-- Shows the alert window for an auto-demote, or adds it to the one already showing.
function AutoLog:ShowAlert(entry)
    table.insert(self.alertEntries, 1, entry)
    local n = #self.alertEntries
    FurysGuildToolset_AutoAlertTitle:SetText(n == 1 and zo_strformat(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED), entry.who)
        or string.format(GetString(SI_FURYSGUILDTOOLSET_MEMBERS_AUTO_DEMOTED), n))
    local lines = {}
    for i = 1, math.min(n, ALERT_MAX_LINES) do
        local e = self.alertEntries[i]
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_TO_IN_TOOK),
            Time(e.ts), e.who, e.fromRank or "?", e.toRank, e.guild, e.amount, e.rule)
    end
    if n > ALERT_MAX_LINES then
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_OPEN_LOG_SHOWS_THEM), n - ALERT_MAX_LINES)
    end
    FurysGuildToolset_AutoAlertBody:SetText(table.concat(lines, "\n"))
    FurysGuildToolset_AutoAlert:SetHeight(20 + FurysGuildToolset_AutoAlertTitle:GetTextHeight() + 14 + FurysGuildToolset_AutoAlertBody:GetTextHeight() + 18 + 30 + 20)
    PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
    -- 2026.12.23.05 (full review C9): the window does not open (and take the mouse) in the middle
    -- of a fight. The sound plays now; the window opens when the fight is over.
    if not IsUnitInCombat("player") then
        U.ShowOnTop(FurysGuildToolset_AutoAlert)
        return
    end
    if self.alertWaits then return end
    self.alertWaits = true
    EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_AutoAlertWait", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
        if inCombat then return end
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_AutoAlertWait", EVENT_PLAYER_COMBAT_STATE)
        self.alertWaits = false
        U.ShowOnTop(FurysGuildToolset_AutoAlert)
    end)
end

function AutoLog:HideAlert()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_AutoAlert)
end

function AutoLog:OpenLogFromAlert()
    self:HideAlert()
    GT.Report:Show("auto")
end

-- Auto-demote ---------------------------------------------------------------

-- info: guildId, name, fromRank, toRank, toRankIndex, kind, amount ("52 stacks"),
-- rule ("demote at 50 stacks in 24h"), windowHours, firstTs, lastTs,
-- withdrawals = { { ts =, text = "3x Dreugh Wax" }, ... } oldest first, mail = "queued" | "off"
function AutoLog:RecordDemotion(info)
    local list, more = {}, 0
    for i, w in ipairs(info.withdrawals) do
        if i <= MAX_WITHDRAWALS_KEPT then list[#list + 1] = { ts = w.ts, text = w.text } else more = more + 1 end
    end
    local entry = self:Add({
        kind = "demote", g = info.guildId, guild = U.GuildName(info.guildId), who = info.name,
        fromRank = info.fromRank, toRank = info.toRank, toRankIndex = info.toRankIndex,
        amount = info.amount, rule = info.rule, firstTs = info.firstTs, lastTs = info.lastTs,
        withdrawals = list, moreWithdrawals = more, rankState = "pending", mail = info.mail,
    })
    self.pendingRank[tostring(entry.g) .. ":" .. entry.who] = entry
    zo_callLater(function() self:CheckRank(entry, true) end, RANK_CONFIRM_TIMEOUT_MS)

    if self.sv.alertWindow then
        self:ShowAlert(entry)
    else
        self:Notice(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED), entry.who),
            zo_strformat(GetString(SI_FURYSGUILDTOOLSET_TO_IN_TOOK_FGT_AUTO), entry.fromRank or "?", entry.toRank, entry.guild, entry.amount),
            SOUNDS.GENERAL_ALERT_ERROR)
    end
    U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_IN_TO), entry.who, entry.guild, entry.fromRank or "?", entry.toRank)
    U.Inbox(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_IN_TO_TOOK), entry.who, entry.guild, entry.fromRank or "?", entry.toRank, entry.amount), "bad", "auto")
    U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_WHY_TOOK_FROM_THE_GUILD_BANK),
        entry.amount, U.ShownDate(entry.firstTs), U.ShownDate(entry.lastTs), entry.rule)
    for i = 1, math.min(CHAT_WITHDRAWALS, #list) do
        U.Tell("auto", "imp", "    %s  %s", Time(list[i].ts), list[i].text)
    end
    local hidden = #list + more - CHAT_WITHDRAWALS
    if hidden > 0 then U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_AND_MORE_FULL_LIST_FGT_AUTO), hidden) end
    if entry.mail == "queued" then
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_MAIL_THE_DEMOTION_MAIL_WILL_BE))
    else
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_MAIL_AUTOMATIC_MAIL_IS_OFF_RIGHT))
    end
    return entry
end

-- Confirms the rank change from the roster. final = the timeout ran out.
function AutoLog:CheckRank(entry, final)
    if entry.rankState ~= "pending" then return end
    local rankIndex = U.GetMemberRank(entry.g, entry.who)
    local key = tostring(entry.g) .. ":" .. entry.who
    if rankIndex and entry.toRankIndex and rankIndex == entry.toRankIndex then
        entry.rankState = "confirmed"
        self.pendingRank[key] = nil
        U.Tell("auto", "minor", GetString(SI_FURYSGUILDTOOLSET_RANK_CHANGE_CONFIRMED_IS_NOW_IN), entry.who, entry.toRank, entry.guild)
    elseif final then
        entry.rankState = "unconfirmed"
        self.pendingRank[key] = nil
        local now = rankIndex and GetFinalGuildRankName(entry.g, rankIndex) or GetString(SI_FURYSGUILDTOOLSET_NOT_IN_THE_GUILD)
        self:Notice(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_OF_NOT_CONFIRMED), entry.who),
            zo_strformat(GetString(SI_FURYSGUILDTOOLSET_THE_ROSTER_SHOWS_EXPECTED_CHECK_THE), now, entry.toRank),
            SOUNDS.GENERAL_ALERT_ERROR)
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_DEMOTION_NOT_CONFIRMED_IN_SHOWS_AS), entry.who, entry.guild, now, entry.toRank)
        U.Inbox(string.format(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_OF_IN_NOT_CONFIRMED_THE), entry.who, entry.guild, now), "bad", "auto")
    end
    GT.Report:RefreshIfShown()
end

-- ok: server confirmed the mail. reason: why it failed.
function AutoLog:MailResult(entry, ok, reason)
    entry.mailTs = GetTimeStamp()
    if ok then
        entry.mail, entry.mailReason = "sent", nil
        self:Notice(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_SENT_TO), entry.who), GetString(SI_FURYSGUILDTOOLSET_CONFIRMED_BY_THE_SERVER), nil)
        U.Tell("auto", "minor", GetString(SI_FURYSGUILDTOOLSET_MAIL_SENT_THE_DEMOTION_MAIL_TO), entry.who, Time(entry.mailTs))
        U.Inbox(string.format(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_SENT_TO_2), entry.who), "good", "auto")
    else
        entry.mail, entry.mailReason = "failed", reason or "unknown"
        self:Notice(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_TO_FAILED), entry.who),
            zo_strformat(GetString(SI_FURYSGUILDTOOLSET_RIGHT_CLICK_IT_ON_FGT_AUTO), entry.mailReason), SOUNDS.GENERAL_ALERT_ERROR)
        U.Tell("auto", "imp", GetString(SI_FURYSGUILDTOOLSET_MAIL_FAILED_THE_DEMOTION_MAIL_TO),
            entry.who, entry.mailReason)
        U.Inbox(string.format(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_TO_FAILED_SEND_IT), entry.who, entry.mailReason), "bad", "auto")
    end
    GT.Report:RefreshIfShown()
end

-- Sent by hand from Send mail in the right-click menu (opens the compose window; you press Send).
function AutoLog:MailOpenedByHand(entry)
    entry.mail, entry.mailReason, entry.mailTs = "manual", nil, GetTimeStamp()
    GT.Report:RefreshIfShown()
end

-- An auto-demote that was due but didn't happen. Logged once per reason per alert.
function AutoLog:RecordSkipped(guildId, name, reason, amount, rule)
    self:Add({ kind = "skipped", g = guildId, guild = U.GuildName(guildId), who = name, reason = reason, amount = amount, rule = rule })
    U.Alert(zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DIDN_T_AUTO_DEMOTE_IN_THEY), name, U.GuildName(guildId), reason, amount, rule), { tab = "auto", level = "warn" })
end

function AutoLog:RecordCapReached(limit)
    self:Add({ kind = "cap", reason = string.format("auto-demote limit of %d per session reached", limit) })
    self:Notice(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_LIMIT_REACHED), string.format(GetString(SI_FURYSGUILDTOOLSET_THIS_SESSION_THE_REST_WAIT_IN), limit), SOUNDS.GENERAL_ALERT_ERROR)
    U.Inbox(string.format(GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_LIMIT_REACHED_THIS_SESSION), limit), "warn", "bank")
end

-- Hopper added to the watchlist. 2026.12.13.26 (Albert, B1 + C5): kept here for the record only.
-- It doesn't count as new (Bad Guys counts the hopper), and the hopper's own alert says it was
-- added to the watchlist, so there is no second chat line or inbox notice.
function AutoLog:RecordWatchlist(guildId, name, reason)
    local entry = self:Add({ kind = "watchlist", g = guildId, guild = U.GuildName(guildId), who = name, reason = reason })
    entry.new = nil
end

-- 2026.12.13.26 (Albert, C1): words for the newest entry not reviewed yet, for the History line
-- and the Command Center: "Auto-demoted @Name in Guild". nil when nothing is new.
local KIND_WORD = { demote = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_2), skipped = GetString(SI_FURYSGUILDTOOLSET_NOT_DEMOTED), cap = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTE_LIMIT_REACHED), watchlist = GetString(SI_FURYSGUILDTOOLSET_WATCHLISTED) }
function AutoLog:NewestNewText()
    local entries = self.sv.entries
    for i = #entries, 1, -1 do
        local e = entries[i]
        if e.new then
            local text = KIND_WORD[e.kind] or e.kind or GetString(SI_FURYSGUILDTOOLSET_ACTION_2)
            if e.who then text = text .. " " .. e.who end
            if e.guild then text = string.format(GetString(SI_FURYSGUILDTOOLSET_TEXT_IN_GUILD), text, e.guild) end
            return text
        end
    end
    return nil
end

-- Opens History on the Auto category with only the new entries showing.
function AutoLog:ShowNew()
    self:Filter().show = "new"
    GT.Report:Show("auto")
end

-- Report tab ------------------------------------------------------------------

local KIND_LABEL = {
    demote = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_3),
    skipped = GetString(SI_FURYSGUILDTOOLSET_NOT_DEMOTED_2),
    cap = GetString(SI_FURYSGUILDTOOLSET_LIMIT_REACHED),
    watchlist = GetString(SI_FURYSGUILDTOOLSET_WATCHLISTED_2),
}

local function RankStateText(e)
    if e.rankState == "confirmed" then return GetString(SI_FURYSGUILDTOOLSET_RANK_CONFIRMED) end
    if e.rankState == "unconfirmed" then return GetString(SI_FURYSGUILDTOOLSET_RANK_NOT_CONFIRMED) end
    return GetString(SI_FURYSGUILDTOOLSET_WAITING_SERVER)
end

local function MailText(e)
    if e.mail == "sent" then return string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_SENT_TIME), Time(e.mailTs)) end
    if e.mail == "failed" then return string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_FAILED_REASON), e.mailReason or "?") end
    if e.mail == "queued" then return GetString(SI_FURYSGUILDTOOLSET_MAIL_SENDING) end
    if e.mail == "manual" then return string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_OPENED_BY_YOU_TIME), Time(e.mailTs)) end
    return GetString(SI_FURYSGUILDTOOLSET_AUTO_MAIL_OFF)
end

local function PlainMail(e)
    return (MailText(e):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function PlainRank(e)
    return (RankStateText(e):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function AutoLog:GetTooltip(e)
    local lines = { U.ShownDate(e.ts) }
    if e.kind == "demote" then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_IN_TO), e.who, e.guild, e.fromRank or "?", e.toRank)
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_RULE_TEXT), e.rule)
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_BETWEEN_AND), e.amount, U.ShownDate(e.firstTs), U.ShownDate(e.lastTs))
        for i = 1, math.min(25, #e.withdrawals) do
            local w = e.withdrawals[i]
            lines[#lines + 1] = string.format("  %s  %s", os.date("%m-%d %H:%M", w.ts), w.text)
        end
        local hidden = #e.withdrawals + (e.moreWithdrawals or 0) - 25
        if hidden > 0 then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_EXPORT_COPY_SHOWS_ALL), hidden) end
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_CHANGE_TEXT), PlainRank(e))
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_DEMOTION_MAIL_TEXT), PlainMail(e))
        if e.note == "added" then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_ADDED_TEXT), e.noteLine or "")
        elseif e.note then
            lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_NOTE_NOT_ADDED_REASON), e.note)
        end
    elseif e.reason then
        if e.who then lines[#lines + 1] = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_IN_3), e.who, e.guild) end
        lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_WHY_REASON), e.reason)
        if e.amount then lines[#lines + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_TOOK_RULE), e.amount, e.rule) end
    end
    return table.concat(lines, "\n")
end

local function FindBankCase(e)
    local bank = GT:GetModule("bank")
    for _, case in ipairs(bank.sv.cases) do
        if case.autoDemoted and case.guildId == e.g and case.name == e.who
            and (case.firstTs or case.lastTs) <= e.lastTs and case.lastTs >= e.lastTs then
            return bank, case
        end
    end
end

function AutoLog:GetRow(e)
    -- 1.34.61 (Albert: the tabs should feel like Members): one row of columns.
    local details
    if e.kind == "demote" then
        details = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_TO_TOOK), e.fromRank or "?", e.toRank, e.amount)
    else
        details = e.reason or ""
    end
    local cells = { e.new and (GetString(SI_FURYSGUILDTOOLSET_NEW)) or "", U.FormatDate(e.ts), KIND_LABEL[e.kind] or e.kind, e.who or "-",
        e.guild or "-", details, e.kind == "demote" and RankStateText(e) or "-", e.kind == "demote" and MailText(e) or "-" }
    local actions = {}
    if e.kind == "demote" and e.mail ~= "sent" and e.mail ~= "queued" and U.IsMember(e.g, e.who) then
        local bank, case = FindBankCase(e)
        if case then
            actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SEND_THE_DEMOTION_MAIL), tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_DEMOTION_MAIL_FOR_YOU), fn = function()
                case.mailPending = nil
                bank:MailDemotion(case)
                self:MailOpenedByHand(e)
            end }
        end
    end
    if e.new then
        actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_MARK_REVIEWED), tip = GetString(SI_FURYSGUILDTOOLSET_MARKS_THIS_AS_REVIEWED_SO_IT), fn = function()
            e.new = nil
            GT.Report:RefreshIfShown()
        end }
    end
    actions[#actions + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_LOG), tip = GetString(SI_FURYSGUILDTOOLSET_DELETES_THIS_ENTRY_FROM_THE_LOG), fn = function()
        for i, x in ipairs(self.sv.entries) do
            if x == e then table.remove(self.sv.entries, i) break end
        end
        GT.Report:RefreshIfShown()
    end }
    for _, item in ipairs(GT.Report.ContactItems(e.who, { guildId = e.g })) do actions[#actions + 1] = item end
    return GT.Report.AddMenu({ cells = cells, sortKeys = { [2] = -(e.ts or 0) }, tooltip = self:GetTooltip(e) }, actions)
end

-- 2026.12.11.07 (Albert): Show, Guild and History's search box narrow the list.
local SHOW_CHOICES = {
    { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_EVERYTHING) },
    { id = "new", label = GetString(SI_FURYSGUILDTOOLSET_NEW_2) },
    { id = "demote", label = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_2) },
    { id = "skipped", label = GetString(SI_FURYSGUILDTOOLSET_NOT_DEMOTED) },
    { id = "watchlist", label = GetString(SI_FURYSGUILDTOOLSET_WATCHLISTED) },
}

function AutoLog:Filter()
    local f = self.sv.filter
    if not f then
        f = { show = "all", guildId = 0 }
        self.sv.filter = f
    end
    return f
end

function AutoLog:Matches(e)
    local f = self:Filter()
    if f.show == "new" and not e.new then return false end
    if f.show == "demote" and e.kind ~= "demote" then return false end
    if f.show == "skipped" and e.kind ~= "skipped" and e.kind ~= "cap" then return false end
    if f.show == "watchlist" and e.kind ~= "watchlist" then return false end
    if not GT.Report.GuildShown(f.guildId, e.g) then return false end   -- 2026.12.11.09: several guilds
    local search = zo_strlower(zo_strtrim(GT.HistoryTab.filter.search or ""))
    if search ~= "" then
        local text = zo_strlower(table.concat({ e.who or "", e.guild or "", e.reason or "", e.rule or "", e.toRank or "" }, " "))
        if not text:find(search, 1, true) then return false end
    end
    return true
end

function AutoLog:GetVisible()
    local list = {}
    for i = #self.sv.entries, 1, -1 do
        local e = self.sv.entries[i]
        if (not e.g or GT:IsAlertGuild(e.g)) and self:Matches(e) then list[#list + 1] = e end
    end
    return list
end

-- 1.34.61: the columns, the same look as the Members tab (click a heading to sort).
function AutoLog:TabColumns()
    local columns = {
        { title = GetString(SI_FURYSGUILDTOOLSET_NEW_2), width = 44, tip = GetString(SI_FURYSGUILDTOOLSET_NEW_NOT_REVIEWED_YET_RIGHT_CLICK) },
        { title = GetString(SI_FURYSGUILDTOOLSET_WHEN), width = 140 },
        { title = GetString(SI_FURYSGUILDTOOLSET_WHAT), width = 120, tip = GetString(SI_FURYSGUILDTOOLSET_AUTO_DEMOTED_NOT_DEMOTED_AND_WHY) },
        { title = GetString(SI_FURYSGUILDTOOLSET_MEMBER), width = 140 },
        { title = GetString(SI_FURYSGUILDTOOLSET_GUILD_2), width = 120 },
        { title = GetString(SI_FURYSGUILDTOOLSET_DETAILS), width = 200, tip = GetString(SI_FURYSGUILDTOOLSET_FROM_WHICH_RANK_TO_WHICH_AND) },
        { title = GetString(SI_FURYSGUILDTOOLSET_RANK), width = 130, tip = GetString(SI_FURYSGUILDTOOLSET_WHETHER_THE_SERVER_CONFIRMED_THE_NEW) },
    }
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = GetString(SI_FURYSGUILDTOOLSET_MAIL), width = math.max(120, 1140 - used), tip = GetString(SI_FURYSGUILDTOOLSET_WHETHER_THE_DEMOTION_MAIL_WENT_OUT) }
    return columns
end

function AutoLog:TabRows()
    local rows = {}
    for _, e in ipairs(self:GetVisible()) do rows[#rows + 1] = self:GetRow(e) end
    return rows
end

function AutoLog:TabExportLines()
    local lines = { "Time\tAction\tGuild\tMember\tFrom rank\tTo rank\tAmount\tRule\tRank change\tMail\tReason / withdrawals" }
    for _, e in ipairs(self:GetVisible()) do
        local detail = e.reason or ""
        if e.kind == "demote" then
            local w = {}
            for _, x in ipairs(e.withdrawals) do w[#w + 1] = os.date("%Y-%m-%d %H:%M", x.ts) .. " " .. x.text end
            if (e.moreWithdrawals or 0) > 0 then w[#w + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_AND_MORE_2), e.moreWithdrawals) end
            detail = table.concat(w, "; ")
        end
        lines[#lines + 1] = (table.concat({ U.FormatDate(e.ts), e.kind, e.guild or "", e.who or "", e.fromRank or "", e.toRank or "",
            e.amount or "", e.rule or "", e.kind == "demote" and PlainRank(e) or "", e.kind == "demote" and PlainMail(e) or "",
            detail }, "\t"):gsub("\n", " "))
    end
    return lines
end

function AutoLog:TabSummary()
    return string.format(GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS_NEWEST_FIRST_KEPT_DAYS), self.sv.keepDays)
end

-- The buttons under History > Auto (2026.12.11.05: the Auto tab's own footer before).
function AutoLog:Footer()
    local f = self:Filter()
    return {
        GT.Report.ChoiceButton(GetString(SI_LIBFURY_W_SHOW), SHOW_CHOICES, f.show,
            GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERYTHING_OR_ONLY_NEW_NOT),
            function(id) f.show = id end),
        GT.Report.GuildChoiceButton(f.guildId, GetString(SI_FURYSGUILDTOOLSET_SHOW_EVERY_GUILD_OR_ONLY_SOME), function(value) f.guildId = value end, true),
        { label = GetString(SI_FURYSGUILDTOOLSET_MARK_ALL_REVIEWED), tip = GetString(SI_FURYSGUILDTOOLSET_MARKS_EVERY_ENTRY_AS_REVIEWED_SO), fn = function()
            for _, e in ipairs(self.sv.entries) do e.new = nil end
            GT.Report:RefreshIfShown()
        end },
        { label = GetString(SI_FURYSGUILDTOOLSET_CLEAR_LOG), tip = GetString(SI_FURYSGUILDTOOLSET_DELETES_EVERY_ENTRY_IN_THIS_LOG), fn = function()
            GT.Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_CLEAR_LOG), GetString(SI_FURYSGUILDTOOLSET_DELETE_EVERY_ENTRY_IN_THE_AUTOMATIC), function()
                self.sv.entries = {}
                GT.Report:RefreshIfShown()
            end)
        end },
    }
end

-- Settings ------------------------------------------------------------------

function AutoLog:TestAlert()
    self:ShowAlert({ ts = GetTimeStamp(), who = "@Example", fromRank = GetString(SI_FURYSGUILDTOOLSET_MEMBER), toRank = GetString(SI_FURYSGUILDTOOLSET_RECRUIT),
        guild = GetString(SI_FURYSGUILDTOOLSET_TEST_NOTHING_CHANGED), amount = GetString(SI_FURYSGUILDTOOLSET_N16_STACKS), rule = GetString(SI_FURYSGUILDTOOLSET_DEMOTE_AT_15_STACKS_PER_DAY) })
end

function AutoLog:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = GetString(SI_FURYSGUILDTOOLSET_AUTOMATIC_ACTIONS),
      -- 1.34.84: "on" while at least one guild you get alerts from auto-demotes.
      state = function()
          local bank = GT:GetModule("bank")
          for _, guildId in ipairs(GT.Util.GetGuildIds()) do
              if GT:IsAlertGuild(guildId) and bank:G(guildId).autoDemote then return true end
          end
          return false
      end, controls = {
        { type = "description", text = GetString(SI_FURYSGUILDTOOLSET_EVERY_AUTOMATIC_ACTION_AUTO_DEMOTE_THE) },
        GT.Settings:RulesButton(GetString(SI_FURYSGUILDTOOLSET_OPENS_THE_GUILD_RULES_PAGE_WHERE)),
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_ALERT_WINDOW_FOR_AUTO_DEMOTES),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_OPENS_A_BIG_ALERT_WINDOW_WHEN),
          getFunc = LibFury.SvGet(sv, "alertWindow"), setFunc = LibFury.SvSet(sv, "alertWindow"), default = defaults.alertWindow },
        { type = "button", name = GetString(SI_FURYSGUILDTOOLSET_TEST_THE_ALERT_WINDOW), tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_ALERT_WINDOW_WITH_A),
          func = function() self:TestAlert() end },
        { type = "checkbox", name = GetString(SI_FURYSGUILDTOOLSET_LARGE_ON_SCREEN_NOTICE),
          tooltip = GetString(SI_FURYSGUILDTOOLSET_SHOWS_A_LARGE_NOTICE_IN_THE),
          getFunc = LibFury.SvGet(sv, "bigNotice"), setFunc = LibFury.SvSet(sv, "bigNotice"), default = defaults.bigNotice },
        { type = "slider", name = GetString(SI_FURYSGUILDTOOLSET_KEEP_THE_LOG_FOR_DAYS), min = 7, max = 365, step = 1,
          getFunc = LibFury.SvGet(sv, "keepDays"), setFunc = LibFury.SvSet(sv, "keepDays"), default = defaults.keepDays },
    } }
end
