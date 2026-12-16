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
        U.Tell("auto", "imp", "%d automatic %s you haven't reviewed. Type /fgt auto.", n, n == 1 and "action" or "actions")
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

-- Large center-screen notice plus the usual corner alert.
function AutoLog:Notice(title, subtitle, sound)
    ZO_Alert(UI_ALERT_CATEGORY_ALERT, sound, title)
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
    FurysGuildToolset_AutoAlertTitle:SetText(n == 1 and zo_strformat("Auto-demoted <<1>>", entry.who)
        or string.format("%d members auto-demoted", n))
    local lines = {}
    for i = 1, math.min(n, ALERT_MAX_LINES) do
        local e = self.alertEntries[i]
        lines[#lines + 1] = zo_strformat("|cB4B0D8<<1>>|r  |cFFC857<<2>>|r: <<3>> to <<4>> in <<5>>. Took <<6>> (<<7>>).",
            Time(e.ts), e.who, e.fromRank or "?", e.toRank, e.guild, e.amount, e.rule)
    end
    if n > ALERT_MAX_LINES then
        lines[#lines + 1] = string.format("|cB4B0D8...and %d more. Open log shows them all.|r", n - ALERT_MAX_LINES)
    end
    FurysGuildToolset_AutoAlertBody:SetText(table.concat(lines, "\n"))
    FurysGuildToolset_AutoAlert:SetHeight(20 + FurysGuildToolset_AutoAlertTitle:GetTextHeight() + 14 + FurysGuildToolset_AutoAlertBody:GetTextHeight() + 18 + 30 + 20)
    PlaySound(SOUNDS.GENERAL_ALERT_ERROR)
    U.ShowOnTop(FurysGuildToolset_AutoAlert)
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
        self:Notice(zo_strformat("Auto-demoted <<1>>", entry.who),
            zo_strformat("<<1>> to <<2>> in <<3>>. Took <<4>>. /fgt auto", entry.fromRank or "?", entry.toRank, entry.guild, entry.amount),
            SOUNDS.GENERAL_ALERT_ERROR)
    end
    U.Tell("auto", "imp", "|cFFA45CAUTO-DEMOTED|r %s in %s: %s to %s.", entry.who, entry.guild, entry.fromRank or "?", entry.toRank)
    U.Inbox(zo_strformat("Auto-demoted <<1>> in <<2>>: <<3>> to <<4>>, took <<5>>.", entry.who, entry.guild, entry.fromRank or "?", entry.toRank, entry.amount), "bad", "auto")
    U.Tell("auto", "imp", "  Why: took %s from the guild bank between %s and %s (rule: %s).",
        entry.amount, U.FormatDate(entry.firstTs), U.FormatDate(entry.lastTs), entry.rule)
    for i = 1, math.min(CHAT_WITHDRAWALS, #list) do
        U.Tell("auto", "imp", "    %s  %s", Time(list[i].ts), list[i].text)
    end
    local hidden = #list + more - CHAT_WITHDRAWALS
    if hidden > 0 then U.Tell("auto", "imp", "    ...and %d more. Full list: /fgt auto, hover the row.", hidden) end
    if entry.mail == "queued" then
        U.Tell("auto", "imp", "  Mail: the demotion mail will be sent automatically. You'll get a notice when the server confirms it.")
    else
        U.Tell("auto", "imp", "  Mail: automatic mail is off. Right-click it on /fgt auto or /fgt bank and pick Send the demotion mail.")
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
        U.Tell("auto", "minor", "Rank change confirmed: %s is now %s in %s.", entry.who, entry.toRank, entry.guild)
    elseif final then
        entry.rankState = "unconfirmed"
        self.pendingRank[key] = nil
        local now = rankIndex and GetFinalGuildRankName(entry.g, rankIndex) or "not in the guild"
        self:Notice(zo_strformat("Demotion of <<1>> not confirmed", entry.who),
            zo_strformat("The roster shows <<1>> (expected <<2>>). Check the guild roster.", now, entry.toRank),
            SOUNDS.GENERAL_ALERT_ERROR)
        U.Tell("auto", "imp", "|cFF6B86Demotion not confirmed|r: %s in %s shows as %s, expected %s.", entry.who, entry.guild, now, entry.toRank)
        U.Inbox(string.format("Demotion of %s in %s not confirmed: the roster shows %s.", entry.who, entry.guild, now), "bad", "auto")
    end
    GT.Report:RefreshIfShown()
end

-- ok: server confirmed the mail. reason: why it failed.
function AutoLog:MailResult(entry, ok, reason)
    entry.mailTs = GetTimeStamp()
    if ok then
        entry.mail, entry.mailReason = "sent", nil
        self:Notice(zo_strformat("Demotion mail sent to <<1>>", entry.who), "Confirmed by the server.", nil)
        U.Tell("auto", "minor", "|c5EE6A0Mail sent|r: the demotion mail to %s was delivered to the server at %s.", entry.who, Time(entry.mailTs))
        U.Inbox(string.format("Demotion mail sent to %s.", entry.who), "good", "auto")
    else
        entry.mail, entry.mailReason = "failed", reason or "unknown"
        self:Notice(zo_strformat("Demotion mail to <<1>> FAILED", entry.who),
            zo_strformat("<<1>>. Right-click it on /fgt auto and pick Send the demotion mail.", entry.mailReason), SOUNDS.GENERAL_ALERT_ERROR)
        U.Tell("auto", "imp", "|cFF6B86Mail failed|r: the demotion mail to %s was not sent (%s). Right-click it on /fgt auto or /fgt bank and pick Send the demotion mail.",
            entry.who, entry.mailReason)
        U.Inbox(string.format("Demotion mail to %s failed (%s). Send it again from History > Auto.", entry.who, entry.mailReason), "bad", "auto")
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
    U.Alert(zo_strformat("Didn't auto-demote <<1>> in <<2>>: <<3>>. They took <<4>> (rule: <<5>>).", name, U.GuildName(guildId), reason, amount, rule), { tab = "auto", level = "warn" })
end

function AutoLog:RecordCapReached(limit)
    self:Add({ kind = "cap", reason = string.format("auto-demote limit of %d per session reached", limit) })
    self:Notice("Auto-demote limit reached", string.format("%d this session. The rest wait in /fgt bank.", limit), SOUNDS.GENERAL_ALERT_ERROR)
    U.Inbox(string.format("Auto-demote limit reached (%d this session). The rest wait on the Bank tab.", limit), "warn", "bank")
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
local KIND_WORD = { demote = "Auto-demoted", skipped = "Not demoted", cap = "Auto-demote limit reached", watchlist = "Watchlisted" }
function AutoLog:NewestNewText()
    local entries = self.sv.entries
    for i = #entries, 1, -1 do
        local e = entries[i]
        if e.new then
            local text = KIND_WORD[e.kind] or e.kind or "Action"
            if e.who then text = text .. " " .. e.who end
            if e.guild then text = text .. " in " .. e.guild end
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
    demote = "|cFFA45CAuto-demoted|r",
    skipped = "|cFFC857Not demoted|r",
    cap = "|cFFC857Limit reached|r",
    watchlist = "|cA08CFFWatchlisted|r",
}

local function RankStateText(e)
    if e.rankState == "confirmed" then return "|c5EE6A0rank confirmed|r" end
    if e.rankState == "unconfirmed" then return "|cFF6B86rank NOT confirmed|r" end
    return "|cB4B0D8waiting server|r"
end

local function MailText(e)
    if e.mail == "sent" then return "|c5EE6A0mail sent " .. Time(e.mailTs) .. "|r" end
    if e.mail == "failed" then return "|cFF6B86mail failed: " .. (e.mailReason or "?") .. "|r" end
    if e.mail == "queued" then return "|cB4B0D8mail sending...|r" end
    if e.mail == "manual" then return "|cB4B0D8mail opened by you " .. Time(e.mailTs) .. "|r" end
    return "|cFFC857auto mail off|r"
end

local function PlainMail(e)
    return (MailText(e):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function PlainRank(e)
    return (RankStateText(e):gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

function AutoLog:GetTooltip(e)
    local lines = { U.FormatDate(e.ts) }
    if e.kind == "demote" then
        lines[#lines + 1] = zo_strformat("<<1>> in <<2>>: <<3>> to <<4>>", e.who, e.guild, e.fromRank or "?", e.toRank)
        lines[#lines + 1] = "Rule: " .. e.rule
        lines[#lines + 1] = string.format("Took %s between %s and %s:", e.amount, U.FormatDate(e.firstTs), U.FormatDate(e.lastTs))
        for i = 1, math.min(25, #e.withdrawals) do
            local w = e.withdrawals[i]
            lines[#lines + 1] = string.format("  %s  %s", os.date("%m-%d %H:%M", w.ts), w.text)
        end
        local hidden = #e.withdrawals + (e.moreWithdrawals or 0) - 25
        if hidden > 0 then lines[#lines + 1] = string.format("  ...and %d more (Export / copy shows all)", hidden) end
        lines[#lines + 1] = "Rank change: " .. PlainRank(e)
        lines[#lines + 1] = "Demotion mail: " .. PlainMail(e)
        if e.note == "added" then
            lines[#lines + 1] = "Guild note: added \"" .. (e.noteLine or "") .. "\""
        elseif e.note then
            lines[#lines + 1] = "Guild note: not added (" .. e.note .. ")"
        end
    elseif e.reason then
        if e.who then lines[#lines + 1] = zo_strformat("<<1>> in <<2>>", e.who, e.guild) end
        lines[#lines + 1] = "Why: " .. e.reason
        if e.amount then lines[#lines + 1] = string.format("Took %s (rule: %s)", e.amount, e.rule) end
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
        details = zo_strformat("<<1>> to <<2>>, took <<3>>", e.fromRank or "?", e.toRank, e.amount)
    else
        details = e.reason or ""
    end
    local cells = { e.new and "|c5CC2FFNEW|r" or "", U.FormatDate(e.ts), KIND_LABEL[e.kind] or e.kind, e.who or "-",
        e.guild or "-", details, e.kind == "demote" and RankStateText(e) or "-", e.kind == "demote" and MailText(e) or "-" }
    local actions = {}
    if e.kind == "demote" and e.mail ~= "sent" and e.mail ~= "queued" and U.IsMember(e.g, e.who) then
        local bank, case = FindBankCase(e)
        if case then
            actions[#actions + 1] = { label = "Send the demotion mail", tip = "Opens the demotion mail for you to review and send.", fn = function()
                case.mailPending = nil
                bank:MailDemotion(case)
                self:MailOpenedByHand(e)
            end }
        end
    end
    if e.new then
        actions[#actions + 1] = { label = "Mark reviewed", tip = "Marks this as reviewed so it no longer counts as new.", fn = function()
            e.new = nil
            GT.Report:RefreshIfShown()
        end }
    end
    actions[#actions + 1] = { label = "Remove from log", tip = "Deletes this entry from the log.", fn = function()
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
    { id = "all", label = "Everything" },
    { id = "new", label = "New" },
    { id = "demote", label = "Auto-demoted" },
    { id = "skipped", label = "Not demoted" },
    { id = "watchlist", label = "Watchlisted" },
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
        { title = "New", width = 44, tip = "NEW = not reviewed yet. Right-click a row and pick Mark reviewed." },
        { title = "When", width = 140 },
        { title = "What", width = 120, tip = "Auto-demoted, Not demoted (and why), Limit reached, or Watchlisted." },
        { title = "Member", width = 140 },
        { title = "Guild", width = 120 },
        { title = "Details", width = 200, tip = "From which rank to which, and how much they took. Or why. Hover a row for everything." },
        { title = "Rank", width = 130, tip = "Whether the server confirmed the new rank." },
    }
    local used = 0
    for _, c in ipairs(columns) do used = used + c.width + 8 end
    columns[#columns + 1] = { title = "Mail", width = math.max(120, 1140 - used), tip = "Whether the demotion mail went out." }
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
            if (e.moreWithdrawals or 0) > 0 then w[#w + 1] = string.format("...and %d more", e.moreWithdrawals) end
            detail = table.concat(w, "; ")
        end
        lines[#lines + 1] = (table.concat({ U.FormatDate(e.ts), e.kind, e.guild or "", e.who or "", e.fromRank or "", e.toRank or "",
            e.amount or "", e.rule or "", e.kind == "demote" and PlainRank(e) or "", e.kind == "demote" and PlainMail(e) or "",
            detail }, "\t"):gsub("\n", " "))
    end
    return lines
end

function AutoLog:TabSummary()
    return string.format("Automatic actions, newest first, kept %d days. Hover a row for the full reason.", self.sv.keepDays)
end

-- The buttons under History > Auto (2026.12.11.05: the Auto tab's own footer before).
function AutoLog:Footer()
    local f = self:Filter()
    return {
        GT.Report.ChoiceButton("Show: ", SHOW_CHOICES, f.show,
            "Show everything, or only new (not reviewed), auto-demotes, demotions that didn't happen (and why), or hoppers added to the watchlist.",
            function(id) f.show = id end),
        GT.Report.GuildChoiceButton(f.guildId, "Show every guild, or only some.", function(value) f.guildId = value end, true),
        { label = "Mark all reviewed", tip = "Marks every entry as reviewed so none count as new.", fn = function()
            for _, e in ipairs(self.sv.entries) do e.new = nil end
            GT.Report:RefreshIfShown()
        end },
        { label = "Clear log", tip = "Deletes every entry in this log. Asks first.", fn = function()
            GT.Actions.Confirm("Clear log", "Delete every entry in the automatic actions log?", function()
                self.sv.entries = {}
                GT.Report:RefreshIfShown()
            end)
        end },
    }
end

-- Settings ------------------------------------------------------------------

function AutoLog:TestAlert()
    self:ShowAlert({ ts = GetTimeStamp(), who = "@Example", fromRank = "Member", toRank = "Recruit",
        guild = "Test (nothing changed)", amount = "16 stacks", rule = "demote at 15 stacks per day" })
end

function AutoLog:BuildSettings(options)
    local sv, defaults = self.sv, self.defaults
    options[#options + 1] = { type = "submenu", name = "Automatic actions",
      -- 1.34.84: "on" while at least one guild you get alerts from auto-demotes.
      state = function()
          local bank = GT:GetModule("bank")
          for _, guildId in ipairs(GT.Util.GetGuildIds()) do
              if GT:IsAlertGuild(guildId) and bank:G(guildId).autoDemote then return true end
          end
          return false
      end, controls = {
        { type = "description", text = "Every automatic action (auto-demote, the automatic demotion mail, hoppers added to the watchlist) is announced in chat with the reason and kept in History > Auto (/fgt auto). Whether each guild auto-demotes and sends the demotion mail is set in each guild's box on the Guild rules page." },
        GT.Settings:RulesButton("Opens the Guild rules page, where auto-demote and the automatic demotion mail are turned on or off for each guild."),
        { type = "checkbox", name = "Alert window for auto-demotes",
          tooltip = "Opens a big alert window when someone is auto-demoted. It stays on screen until you close it with its Close button, the X or Esc. Several demotions in a row are listed in the same window. Off: a short notice that fades by itself instead.",
          getFunc = function() return sv.alertWindow end, setFunc = function(v) sv.alertWindow = v end, default = defaults.alertWindow },
        { type = "button", name = "Test the alert window", tooltip = "Shows the alert window with a made-up demotion so you can see it. Nothing is changed in any guild and nothing is logged.",
          func = function() self:TestAlert() end },
        { type = "checkbox", name = "Large on-screen notice",
          tooltip = "Shows a large notice in the middle of the screen when the demotion mail is sent or fails, and when a demotion can't be confirmed (and for auto-demotes when the alert window is off).",
          getFunc = function() return sv.bigNotice end, setFunc = function(v) sv.bigNotice = v end, default = defaults.bigNotice },
        { type = "slider", name = "Keep the log for (days)", min = 7, max = 365, step = 1,
          getFunc = function() return sv.keepDays end, setFunc = function(v) sv.keepDays = v end, default = defaults.keepDays },
    } }
end
