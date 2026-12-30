-- Weekly mail: the Events tab's second view; the Guild mail section of the Communications tab
-- (Crier.lua). You copy the week from the sesh calendar page (the day numbers, event names and times),
-- paste it here, and the Toolset writes one guild mail from it with your mail template.

local GT = FurysGuildToolset
local U = GT.Util
local Events = GT.Events
local Trimmed = LibFury.Text.Trimmed
local I = Events.mailInner
local DEFAULT_TEMPLATE = I.DEFAULT_TEMPLATE
local ANSWER_WAIT_MS = 15000           -- no answer from the game by then: say so and unlock Send
local SEND_EVENT = "FurysGuildToolset_EventsMailSend"
local DELETE_EVENT = "FurysGuildToolset_EventsMailDelete"
local UPDATE_EVENT = "FurysGuildToolset_EventsMailUpdate"

-- Saved settings

function Events:MailSV()
    local sv = self.sv
    sv.mail = sv.mail or {}
    local m = sv.mail
    m.ranks = m.ranks or {}
    m.tpl = m.tpl or {}
    m.remind = m.remind or {}
    m.sent = m.sent or {}
    m.handled = m.handled or {}
    m.later = m.later or {}
    if m.week == nil then m.week = true end
    return m
end

local function CanMail(guildId)
    return guildId ~= nil and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER)
end

-- The guild picked for the mail: the saved one while you're still in it, else the first guild
-- where you may send guild mail, else your first guild.
function Events:MailGuild()
    local m = self:MailSV()
    local ids = U.GetGuildIds()
    for _, id in ipairs(ids) do if id == m.guild then return id end end
    for _, id in ipairs(ids) do if CanMail(id) then return id end end
    return ids[1]
end

function Events:MailTemplate(guildId)
    local m = self:MailSV()
    local key = tostring(guildId or 0)
    local t = m.tpl[key]
    if not t then
        t = {}
        m.tpl[key] = t
    end
    for k, v in pairs(DEFAULT_TEMPLATE) do if t[k] == nil then t[k] = v end end
    return t
end

function Events:MailReminder(guildId)
    local m = self:MailSV()
    local key = tostring(guildId or 0)
    local r = m.remind[key]
    if not r then
        r = { rep = "off", wday = 0, mday = 1, hour = 18 }
        m.remind[key] = r
    end
    return r
end

-- Today's date where you are.
local function Today(now)
    local t = os.date("*t", now or GetTimeStamp())
    return { y = t.year, m = t.month, d = t.day }
end
Events.MailToday = Today

-- Ranks

function Events:RankChoices(guildId)
    local list = { { id = "all", label = GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS) } }
    if not guildId then return list end
    for i = 1, GetNumGuildRanks(guildId) do
        list[#list + 1] = { id = GetGuildRankId(guildId, i), label = GetFinalGuildRankName(guildId, i) }
    end
    return list
end

-- The saved rank pick for a guild: "all" or a set { [rankId] = true } (ranks no longer there drop out).
function Events:MailRanks(guildId)
    local m = self:MailSV()
    local value = m.ranks[tostring(guildId or 0)] or "all"
    return GT.Theme.CleanPick(self:RankChoices(guildId), value, "all")
end

-- The rank ids to send to (none = all ranks, as the game's own window does) and their names.
function Events:MailRankIds(guildId)
    local value = self:MailRanks(guildId)
    if type(value) ~= "table" then return {}, GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS_2) end
    local ids, names = {}, {}
    for _, c in ipairs(self:RankChoices(guildId)) do
        if c.id ~= "all" and value[c.id] then
            ids[#ids + 1] = c.id
            names[#names + 1] = c.label
        end
    end
    return ids, table.concat(names, ", ")
end

-- The last weekly mail

local function IsMe(sender)
    if not sender or sender == "" then return false end
    local me = GetDisplayName()
    return sender == me or ZO_FormatUserFacingDisplayName(sender) == ZO_FormatUserFacingDisplayName(me)
end

-- The Toolset's last weekly mail in this guild, if it is still there: by its saved id, or (when
-- the id wasn't known yet) a mail from you with the same subject. Never any other mail.
function Events:OldMail(guildId)
    local sent = self:MailSV().sent[tostring(guildId or 0)]
    if not sent then return nil end
    if sent.id then
        local id = StringToId64(sent.id)
        if IsValidGuildMail(id) then return id end
    end
    local found
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, _, _, _, _, sender = GetGuildMailItemInfo(id)
        if IsMe(sender) and subject == sent.subject then found = id end
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    return found
end

-- Finds the mail just sent (yours, same subject and text, newest) and keeps its id.
function Events:RememberSentMail(guildId)
    local sent = self:MailSV().sent[tostring(guildId or 0)]
    if not sent or sent.id then return end
    local best, bestAge
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, body, _, _, age, sender = GetGuildMailItemInfo(id)
        if IsMe(sender) and subject == sent.subject and body == sent.body and (not bestAge or age < bestAge) then
            best, bestAge = id, age
        end
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    if best then
        sent.id = Id64ToString(best)
        EVENT_MANAGER:UnregisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE)
    end
end

-- Sending

local function ResultText(result)
    local text = GetString("SI_GUILDMAILERRESULT", result)
    if text == "" then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_SAID_NO_RESULT), tostring(result))
    end
    return text
end

function Events:MailProblem(guildId, subject, body)
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    if not CanMail(guildId) then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_YOU_DON_T_HAVE_THE_GUILD), U.GuildName(guildId))
    end
    if Trimmed(subject) == "" and Trimmed(body) == "" then
        return GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_IS_EMPTY_PASTE_THE)
    end
    if ZoUTF8StringLength(subject) > MAIL_MAX_SUBJECT_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_SUBJECT_IS_TOO_LONG_OF), ZoUTF8StringLength(subject),
            MAIL_MAX_SUBJECT_CHARACTERS)
    end
    if ZoUTF8StringLength(body) > MAIL_MAX_BODY_CHARACTERS then
        local text = self:MailSV().week and SI_FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF_2 or SI_FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF
        return string.format(GetString(text), ZoUTF8StringLength(body), MAIL_MAX_BODY_CHARACTERS)
    end
    if self.mailBusy then return GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S) end
    -- Not a second copy of a mail that went out without an answer from the game.
    if GT.GuildMail:AlreadyOut(guildId, subject, body, self:OldMail(guildId)) then
        return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_ALREADY_OUT), U.GuildName(guildId))
    end
    return nil
end

function Events:AskSendMail()
    local guildId = self:MailGuild()
    local m = self:MailSV()
    local subject, body = m.subject or "", m.body or ""
    local problem = self:MailProblem(guildId, subject, body)
    if problem then U.Print(problem) return end
    local _, rankNames = self:MailRankIds(guildId)
    local old = self:OldMail(guildId)
    local sent = m.sent[tostring(guildId)]
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_TO_SUBJECT), U.GuildName(guildId), rankNames, subject, body)
    if old and sent then
        text = text
            .. string.format(GetString(SI_FURYSGUILDTOOLSET_THE_LAST_WEEKLY_MAIL_SENT_IS),
                GT.Theme.OsDate("%b %d", sent.at):gsub(" 0", " "))
    elseif GetNumActiveGuildMailsForGuild(guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ALREADY_HAS_GUILD_MAILS_THE_MOST), U.GuildName(guildId), MAX_GUILD_MAIL_PER_GUILD)
        return
    end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL), text, GetString(SI_FURYSGUILDTOOLSET_SEND),
        function() self:SendMail(guildId, subject, body) end)
end

function Events:MailDone(text)
    self.mailBusy = nil
    EVENT_MANAGER:UnregisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT)
    EVENT_MANAGER:UnregisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT)
    if text then U.Print(text) end
    self.mailStatus = text
    GT.Report:RefreshIfShown()
end

function Events:SendMail(guildId, subject, body)
    if self:MailProblem(guildId, subject, body) then return end
    local job = { guildId = guildId, subject = subject, body = body }
    self.mailBusy = job
    zo_callLater(function()
        if self.mailBusy == job then
            self:MailDone(GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT))
        end
    end, ANSWER_WAIT_MS)
    local old = self:OldMail(guildId)
    if old then
        EVENT_MANAGER:RegisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT, function(_, result)
            EVENT_MANAGER:UnregisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT)
            if self.mailBusy ~= job then return end
            if result == GUILD_MAIL_RESULT_SUCCESS then
                job.deleted = true
                self:MailSV().sent[tostring(guildId)] = nil
            else
                U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_DELETE_LAST_WEEK_S), ResultText(result))
            end
            self:SendMailNow(job)
        end)
        RequestDeleteGuildMail(old)
    else
        self:SendMailNow(job)
    end
end

function Events:SendMailNow(job)
    local rankIds, rankNames = self:MailRankIds(job.guildId)
    EVENT_MANAGER:RegisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT, function(_, result)
        if self.mailBusy ~= job then return end
        if result == GUILD_MAIL_RESULT_SUCCESS then
            local key = tostring(job.guildId)
            local m = self:MailSV()
            m.sent[key] = { subject = job.subject, body = job.body, at = GetTimeStamp() }
            m.handled[key] = GetTimeStamp()   -- the reminder for this week is done
            m.later[key] = nil
            self:RememberSentMail(job.guildId)
            if not m.sent[key].id then
                EVENT_MANAGER:UnregisterForEvent(UPDATE_EVENT,
                    EVENT_GUILD_MAIL_UPDATE)   -- an older one for another guild would block this one
                EVENT_MANAGER:RegisterForEvent(UPDATE_EVENT, EVENT_GUILD_MAIL_UPDATE, function() self:RememberSentMail(job.guildId) end)
            end
            self:MailDone(string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_SENT_TO), U.GuildName(job.guildId), rankNames,
                job.deleted and (GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_DELETED)) or ""))
        else
            self:MailDone(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_SENT) .. ResultText(result))
        end
    end)
    RequestSendGuildMail(job.guildId, job.subject, job.body, unpack(rankIds))
end

-- The tab

function Events:MailFooter()
    local m = self:MailSV()
    local guildId = self:MailGuild()
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do
        local name = U.GuildName(id)
        guilds[#guilds + 1] = { id = id, label = name, text = CanMail(id) and name
            or ("|c" .. GT.Theme.HEX.MUTED .. string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_NO_GUILD_MAIL_PERMISSION), name)) }
    end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    local footer = {}
    if #guilds > 0 then
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, guildId,
            GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_THAT_GETS_THE_MAIL),
            function(id) m.guild = id; self:MailRefreshPanel() end)
        footer[#footer + 1] = GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANKS), self:RankChoices(guildId),
            self:MailRanks(guildId),
            GetString(SI_FURYSGUILDTOOLSET_WHO_GETS_THE_MAIL_ALL_RANKS),
            function(value) m.ranks[tostring(guildId)] = value end, true)
    end
    footer[#footer + 1] = { label = GetString(SI_LIBFURY_W_CLEAR), width = 90,
        tip = GetString(SI_FURYSGUILDTOOLSET_EMPTIES_THE_PASTE_AND_THE_MAIL),
        fn = function() self:MailClear() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL_2), width = 170, main = true,
        tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SENDS_THE_MAIL),
        fn = function() self:AskSendMail() end }
    return footer
end

function Events:MailSummary()
    local guildId = self:MailGuild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local m = self:MailSV()
    local parts = {}
    if CanMail(guildId) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_OK_YOU_CAN_SEND_GUILD_MAIL) .. U.GuildName(guildId) .. "."
    else
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_PERMISSION_YOUR_RANK_CAN_T) .. U.GuildName(guildId) .. "."
    end
    local sent = m.sent[tostring(guildId)]
    if sent and self:OldMail(guildId) then
        parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_LAST_WEEK_S_MAIL_SENT_IS),
            (GT.Theme.OsDate("%b %d", sent.at):gsub(" 0", " ")))
    end
    parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAILS_OF), GetNumActiveGuildMailsForGuild(guildId),
        MAX_GUILD_MAIL_PER_GUILD)
    if self.mailBusy then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SENDING) end
    return table.concat(parts, "  ")
end

function Events:MailExportLines()
    local m = self:MailSV()
    local lines = { m.subject or "" }
    for line in (tostring(m.body or "") .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    return lines
end

function Events:MailClear()
    local m = self:MailSV()
    m.paste, m.subject, m.body, m.notes = "", "", "", ""
    self.mailLeftOut = nil
    self:MailFillBoxes()
    GT.Report:RefreshIfShown()
end

-- quiet: written as you type or paste, so no "No events found" line.
function Events:MailRead(quiet)
    local m = self:MailSV()
    local ui = self.mailUI
    if ui and ui.done then m.paste = ui.paste:GetText() end
    local today = Today()
    local events, pastedFirst, pastedLast = Events.ParseCalendar(m.paste or "", today)
    if #events == 0 then
        if quiet then return end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NO_EVENTS_FOUND_IN_THE_PASTE))
        return
    end
    local guildId = self:MailGuild()
    local subject, body, count, leftOut = Events.FitMail(self:MailTemplate(guildId), function(tpl)
        return Events.MailText(events, tpl, today, m.week, m.notes, guildId and U.GuildName(guildId),
            pastedFirst, pastedLast, self:MailTraderText(guildId))
    end)
    m.subject, m.body, self.mailLeftOut = subject, body, leftOut
    self:MailFillBoxes()
    if count == 0 and not quiet then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NONE_OF_THE_EVENTS_READ_ARE), #events)
    end
    GT.Report:RefreshIfShown()
end
