-- Guild mail (Communications tab). The View drop-down picks:
--   Active mails           every guild mail still out, with Read, Edit, Copy and Delete on each row
--   Create a new message   any guild mail: subject, text, ranks, Send (GuildMailEdit.lua: changing one that is out)
--   Weekly events          the weekly events mail (EventsMail.lua)

local GT = FurysGuildToolset
local U = GT.Util

local GM = {}
GT.GuildMail = GM

local SEND_EVENT = "FurysGuildToolset_GuildMailSend"
local DELETE_EVENT = "FurysGuildToolset_GuildMailDelete"
local ANSWER_WAIT_MS = 15000
local BODY_BOX_CHARS = 2000   -- the box takes more than a mail does, so the counter can say "too long"

GM.VIEWS = {
    { id = "active", label = GetString(SI_FURYSGUILDTOOLSET_ACTIVE_MAILS),
        tip = GetString(SI_FURYSGUILDTOOLSET_EVERY_GUILD_MAIL_STILL_OUT_IN) },
    { id = "any", label = GetString(SI_FURYSGUILDTOOLSET_CREATE_A_NEW_MESSAGE),
        tip = GetString(SI_FURYSGUILDTOOLSET_WRITE_ANY_GUILD_MAIL_A_SUBJECT) },
    { id = "weekly", label = GetString(SI_FURYSGUILDTOOLSET_WEEKLY_EVENTS),
        tip = GetString(SI_FURYSGUILDTOOLSET_THE_WEEK_S_EVENTS_FROM_THE) },
}

function GM:View()
    local v = GT.sv.mailView
    if v == "active" or v == "any" then return v end
    return "weekly"
end

function GM:SV()
    GT.sv.anyMail = GT.sv.anyMail or {}
    local m = GT.sv.anyMail
    m.ranks = m.ranks or {}
    return m
end

local function CanMail(guildId)
    return guildId ~= nil and DoesPlayerHaveGuildPermission(guildId, GUILD_PERMISSION_SEND_DELETE_GUILD_MAILER)
end

local function ResultText(result)
    local text = GetString("SI_GUILDMAILERRESULT", result)
    if text == "" then
        text = string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GAME_SAID_NO_RESULT), tostring(result))
    end
    return text
end

-- The View drop-down, first in the footer of every Guild mail view.
function GM:ViewButton()
    return GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_VIEW_2), self.VIEWS, self:View(),
        GetString(SI_FURYSGUILDTOOLSET_PICK_WHAT_TO_SHOW_ACTIVE_MAILS),
        function(id) GT.sv.mailView = id end)
end

-- The Guild drop-down, shared with the Weekly events mail.
function GM:GuildButton()
    local guildId = GT.Events:MailGuild()
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do
        local name = U.GuildName(id)
        guilds[#guilds + 1] = { id = id, label = name, text = CanMail(id) and name
            or ("|c" .. GT.Theme.HEX.MUTED .. string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_NO_GUILD_MAIL_PERMISSION), name)) }
    end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    if #guilds == 0 then return nil end
    return GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_GUILD_3), guilds, guildId,
        GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_WHOSE_GUILD_MAIL_YOU),
        function(id) GT.Events:MailSV().guild = id; GT.Events:MailRefreshPanel(); self:RefreshPanel() end)
end

-- Active mails

GM.COLUMNS = {
    { title = GetString(SI_FURYSGUILDTOOLSET_SUBJECT_2), width = 280, tip = GetString(SI_FURYSGUILDTOOLSET_HOVER_A_ROW_TO_READ_THE) },
    { title = GetString(SI_FURYSGUILDTOOLSET_TO_RANKS), width = 165, tip = GetString(SI_FURYSGUILDTOOLSET_THE_RANKS_THAT_GOT_IT_ALL) },
    { title = GetString(SI_FURYSGUILDTOOLSET_SENT_BY), width = 150 },
    { title = GetString(SI_FURYSGUILDTOOLSET_SENT), width = 95 },
    { title = GetString(SI_FURYSGUILDTOOLSET_RUNS_OUT), width = 85, tip = GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_LASTS_14_DAYS_THEN) },
}

function GM:Mails(guildId)
    local list = {}
    if not guildId then return list end
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, body, _, expiresSecs, ageSecs, sender = GetGuildMailItemInfo(id)
        local names, rankIds = {}, {}
        for _, rankId in ipairs({ GetGuildMailTargetRanks(id) }) do
            local index = GetGuildRankIndex(guildId, rankId)
            if index then
                names[#names + 1] = GetFinalGuildRankName(guildId, index)
                rankIds[#rankIds + 1] = rankId
            end
        end
        list[#list + 1] = { id = id, subject = subject or "", body = body or "", sender = sender or "",
            rankIds = rankIds, age = ageSecs or 0, left = expiresSecs or 0,
            ranks = #names > 0 and table.concat(names, ", ") or GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS) }
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    table.sort(list, function(a, b) return a.age < b.age end)   -- newest first
    return list
end

-- True when a guild mail of yours with this subject and text is already out in the guild (skipId: one
-- that is about to be deleted). The game sometimes gives no answer within ANSWER_WAIT_MS although the
-- mail went out; sending the same mail again then made a second copy.
function GM:AlreadyOut(guildId, subject, body, skipId)
    local me = zo_strlower(GetDisplayName())
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, s, b, _, _, _, sender = GetGuildMailItemInfo(id)
        if s == subject and b == body and zo_strlower(sender or "") == me and not (skipId and AreId64sEqual(id, skipId)) then
            return true
        end
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    return false
end

local function Shown(text)
    return zo_strtrim(tostring(text or "")) ~= "" and (text .. "|r") or GetString(SI_FURYSGUILDTOOLSET_NO_SUBJECT)
end

-- What a mail's row offers: the buttons on the row, and the same with longer names for the right-click menu.
function GM:MailActions(guildId, mail)
    local buttons, items = {}, {}
    local function Offer(short, long, tip, fn)
        buttons[#buttons + 1] = { label = GetString(short), tip = tip, fn = fn }
        items[#items + 1] = { label = GetString(long), tip = tip, fn = fn }
    end
    local canMail = CanMail(guildId)
    Offer(SI_FURYSGUILDTOOLSET_MAIL_READ, SI_FURYSGUILDTOOLSET_READ_THE_WHOLE_MAIL,
        GetString(SI_FURYSGUILDTOOLSET_SHOWS_THE_MAIL_IN_A_SMALL),
        function() GT.Report:ShowCopy((mail.subject ~= "" and (mail.subject .. "\n\n") or "") .. mail.body) end)
    if canMail then
        Offer(SI_FURYSGUILDTOOLSET_EDIT, SI_FURYSGUILDTOOLSET_MAIL_EDIT, GetString(SI_FURYSGUILDTOOLSET_MAIL_EDIT_TIP),
            function() self:StartEdit(guildId, mail) end)
    end
    Offer(SI_LIBFURY_W_COPY, SI_FURYSGUILDTOOLSET_COPY_INTO_A_NEW_MESSAGE, GetString(SI_FURYSGUILDTOOLSET_PUTS_THIS_SUBJECT_AND_TEXT_IN),
        function() self:CopyIntoDraft(mail) end)
    if canMail then
        Offer(SI_LIBFURY_W_DELETE, SI_FURYSGUILDTOOLSET_DELETE_MAIL_ASKS_FIRST,
            string.format(GetString(SI_FURYSGUILDTOOLSET_DELETES_THIS_GUILD_MAIL_FOR_EVERYONE_IN), U.GuildName(guildId)),
            function() self:AskDelete(guildId, mail) end)
        items[#items].divider = true
    end
    return buttons, items
end

function GM:ActiveRows()
    local guildId = GT.Events:MailGuild()
    local rows = {}
    local now = GetTimeStamp()
    for _, mail in ipairs(self:Mails(guildId)) do
        local buttons, items = self:MailActions(guildId, mail)
        local sender = mail.sender ~= "" and ZO_FormatUserFacingDisplayName(mail.sender) or "?"
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { Shown(mail.subject), mail.ranks, sender, U.FormatAgo(now - mail.age), "in " .. U.FormatDuration(mail.left) },
            sortKeys = { [4] = -mail.age, [5] = mail.left },
            tooltip = Shown(mail.subject) .. "\n" .. mail.body .. "|r",
            actions = buttons,
        }, items)
    end
    return rows
end

function GM:ActiveSummary()
    local guildId = GT.Events:MailGuild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_OF_GUILD_MAILS_IN_USE), U.GuildName(guildId),
        GetNumActiveGuildMailsForGuild(guildId), MAX_GUILD_MAIL_PER_GUILD)
    if not CanMail(guildId) then text = text .. GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_CAN_T_SEND_OR) end
    if self.busy then text = text .. GetString(SI_FURYSGUILDTOOLSET_WAITING_FOR_THE_GAME) end
    return text
end

function GM:ActiveExportLines()
    local lines = { "Subject\tTo ranks\tSent by\tSent\tRuns out" }
    local guildId = GT.Events:MailGuild()
    local now = GetTimeStamp()
    for _, mail in ipairs(self:Mails(guildId)) do
        lines[#lines + 1] = table.concat({ mail.subject:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""), mail.ranks, mail.sender,
            U.FormatDate(now - mail.age), U.FormatDate(now + mail.left) }, "\t")
    end
    return lines
end

function GM:Done(text)
    self.busy = nil
    EVENT_MANAGER:UnregisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT)
    EVENT_MANAGER:UnregisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT)
    if text then U.Print(text) end
    GT.Report:RefreshIfShown()
end

function GM:Wait(job)
    self.busy = job
    zo_callLater(function()
        if self.busy == job then
            self:Done(GetString(SI_FURYSGUILDTOOLSET_NO_ANSWER_FROM_THE_GAME_ABOUT_3))
        end
    end, ANSWER_WAIT_MS)
end

-- One request to the game at a time. onResult(ok, reason) runs once the game answers.
function GM:Request(event, code, onResult, send)
    local job = {}
    self:Wait(job)
    EVENT_MANAGER:UnregisterForEvent(event, code)
    EVENT_MANAGER:RegisterForEvent(event, code, function(_, result)
        if self.busy ~= job then return end
        EVENT_MANAGER:UnregisterForEvent(event, code)
        onResult(result == GUILD_MAIL_RESULT_SUCCESS, ResultText(result))
    end)
    send()
end

function GM:RequestDelete(mailId, onResult)
    self:Request(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT, onResult, function() RequestDeleteGuildMail(mailId) end)
end

function GM:RequestSend(guildId, subject, body, onResult)
    local rankIds = self:RankIds(guildId)
    self:Request(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT, onResult,
        function() RequestSendGuildMail(guildId, subject, body, unpack(rankIds)) end)
end

function GM:AskDelete(guildId, mail)
    if self.busy then U.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_3)) return end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_DELETE_GUILD_MAIL),
        string.format(GetString(SI_FURYSGUILDTOOLSET_DELETE_THIS_GUILD_MAIL_IN_FOR),
        U.GuildName(guildId), Shown(mail.subject), ZO_FormatUserFacingDisplayName(mail.sender)), GetString(SI_LIBFURY_W_DELETE), function()
        if not IsValidGuildMail(mail.id) then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_THAT_GUILD_MAIL_IS_ALREADY_GONE)) GT.Report:RefreshIfShown()
            return
        end
        self:RequestDelete(mail.id, function(ok, reason)
            self:Done(ok and string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_DELETED_IN_GUILD), U.GuildName(guildId))
                or string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_DELETED_REASON), reason))
        end)
    end)
end

function GM:ActiveFooter()
    local footer = { self:ViewButton() }
    local guild = self:GuildButton()
    if guild then footer[#footer + 1] = guild end
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_CREATE_A_NEW_MESSAGE),
        tip = GetString(SI_FURYSGUILDTOOLSET_OPENS_VIEW_CREATE_A_NEW_MESSAGE),
        fn = function() GT.sv.mailView = "any"; GT.Report:Refresh() end }
    return footer
end

-- Create a new message

function GM:Ranks(guildId)
    local m = self:SV()
    return GT.Theme.CleanPick(GT.Events:RankChoices(guildId), m.ranks[tostring(guildId or 0)] or "all", "all")
end

function GM:RankIds(guildId)
    local value = self:Ranks(guildId)
    if type(value) ~= "table" then return {}, GetString(SI_FURYSGUILDTOOLSET_ALL_RANKS_2) end
    local ids, names = {}, {}
    for _, c in ipairs(GT.Events:RankChoices(guildId)) do
        if c.id ~= "all" and value[c.id] then
            ids[#ids + 1] = c.id
            names[#names + 1] = c.label
        end
    end
    return ids, table.concat(names, ", ")
end

function GM:CopyIntoDraft(mail)
    self:LeaveEdit(function()
        local m = self:SV()
        m.subject, m.body = mail.subject, mail.body
        GT.sv.mailView = "any"
        self:FillBoxes()
        GT.Report:Refresh()
    end)
end

-- replaces: the id of the mail that goes when this one is sent (Edit), or nil.
function GM:Problem(guildId, subject, body, replaces)
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    if not CanMail(guildId) then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_SEND), U.GuildName(guildId))
    end
    if zo_strtrim(subject) == "" then return GetString(SI_FURYSGUILDTOOLSET_WRITE_A_SUBJECT_FIRST) end
    if zo_strtrim(body) == "" then return GetString(SI_FURYSGUILDTOOLSET_WRITE_THE_MAIL_FIRST) end
    if ZoUTF8StringLength(subject) > MAIL_MAX_SUBJECT_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_SUBJECT_IS_TOO_LONG_OF), ZoUTF8StringLength(subject),
            MAIL_MAX_SUBJECT_CHARACTERS)
    end
    if ZoUTF8StringLength(body) > MAIL_MAX_BODY_CHARACTERS then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_IS_TOO_LONG_OF_2), ZoUTF8StringLength(body), MAIL_MAX_BODY_CHARACTERS)
    end
    if not replaces and GetNumActiveGuildMailsForGuild(guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        return string.format(GetString(SI_FURYSGUILDTOOLSET_ALREADY_HAS_GUILD_MAILS_THE_MOST_2), U.GuildName(guildId),
            MAX_GUILD_MAIL_PER_GUILD)
    end
    if self.busy or GT.Events.mailBusy then
        return GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_3)
    end
    if not replaces and self:AlreadyOut(guildId, subject, body) then
        return zo_strformat(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_ALREADY_OUT), U.GuildName(guildId))
    end
    return nil
end

function GM:AskSend()
    local guildId = GT.Events:MailGuild()
    local m = self:SV()
    local subject, body = m.subject or "", m.body or ""
    local problem = self:Problem(guildId, subject, body)
    if problem then U.Print(problem) return end
    local _, rankNames = self:RankIds(guildId)
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL),
        string.format(GetString(SI_FURYSGUILDTOOLSET_TO_SUBJECT), U.GuildName(guildId), rankNames, subject, body),
        GetString(SI_FURYSGUILDTOOLSET_SEND), function()
        if self:Problem(guildId, subject, body) then return end
        local _, names = self:RankIds(guildId)
        self:RequestSend(guildId, subject, body, function(ok, reason)
            if not ok then
                self:Done(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_SENT) .. reason)
                return
            end
            m.subject, m.body = "", ""
            self:FillBoxes()
            self:Done(string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAIL_SENT_TO_2), U.GuildName(guildId), names))
        end)
    end)
end

function GM:RankButton(guildId)
    return GT.Report.ChoiceButton(GetString(SI_FURYSGUILDTOOLSET_RANKS), GT.Events:RankChoices(guildId), self:Ranks(guildId),
        GetString(SI_FURYSGUILDTOOLSET_WHO_GETS_THE_MAIL_ALL_RANKS_2),
        function(value) self:SV().ranks[tostring(guildId)] = value end, true)
end

function GM:AnyFooter()
    local m = self:SV()
    if m.edit then return self:EditFooter() end
    local guildId = GT.Events:MailGuild()
    local footer = { self:ViewButton() }
    local guild = self:GuildButton()
    if guild then
        footer[#footer + 1] = guild
        footer[#footer + 1] = self:RankButton(guildId)
    end
    footer[#footer + 1] = { label = GetString(SI_LIBFURY_W_CLEAR), width = 90,
        tip = GetString(SI_FURYSGUILDTOOLSET_EMPTIES_THE_SUBJECT_AND_THE_TEXT),
        fn = function() m.subject, m.body = "", ""; self:FillBoxes() end }
    footer[#footer + 1] = { label = GetString(SI_FURYSGUILDTOOLSET_SEND_GUILD_MAIL_2), width = 170, main = true,
        tip = GetString(SI_FURYSGUILDTOOLSET_ASKS_FIRST_THEN_SENDS_THE_MAIL_2),
        fn = function() self:AskSend() end }
    return footer
end

function GM:AnySummary()
    if self:SV().edit then return self:EditSummary() end
    local guildId = GT.Events:MailGuild()
    if not guildId then return GetString(SI_FURYSGUILDTOOLSET_YOU_RE_NOT_IN_A_GUILD) end
    local parts = {}
    if CanMail(guildId) then
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_OK_YOU_CAN_SEND_GUILD_MAIL) .. U.GuildName(guildId) .. "."
    else
        parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_NO_PERMISSION_YOUR_RANK_CAN_T) .. U.GuildName(guildId) .. "."
    end
    parts[#parts + 1] = string.format(GetString(SI_FURYSGUILDTOOLSET_GUILD_MAILS_OF), GetNumActiveGuildMailsForGuild(guildId),
        MAX_GUILD_MAIL_PER_GUILD)
    if self.busy then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SENDING) end
    return table.concat(parts, "  ")
end

function GM:AnyExportLines()
    local m = self:SV()
    local lines = { m.subject or "" }
    for line in (tostring(m.body or "") .. "\n"):gmatch("([^\n]*)\n") do lines[#lines + 1] = line end
    return lines
end

local function Label(name, parent, text, font, color)
    local T = GT.Theme
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetFont(font or T.FONT_BODY)
    label:SetText(text or "")
    T.Paint(label, color or T.TEXT)
    return label
end

local function EditBox(name, parent, multi, maxChars, tip)
    local T = GT.Theme
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, multi and "ZO_MultiLineEditBackdrop_Keyboard"
        or "ZO_SingleLineEditBackdrop_Keyboard")
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Box", back, multi and "ZO_DefaultEditMultiLineForBackdrop"
        or "ZO_DefaultEditForBackdrop")
    edit:SetMaxInputChars(maxChars)
    if multi then
        edit:SetMultiLine(true)
        edit:SetNewLineEnabled(true)
    else
        edit:SetHandler("OnEnter", function(control) control:LoseFocus() end)
    end
    edit:SetHandler("OnEscape", function(control) control:LoseFocus() end)
    T.SkinEdit(back, edit)
    if tip then GT.Report.SetTip(back, tip) end
    return back, edit
end
GM.Label, GM.EditBox = Label, EditBox

-- Built once, the first time View: Create a new message is shown (ui.done only at the end, so a build
-- that fails part way is never retried).
function GM:BuildPanel(parent)
    local T = GT.Theme
    local root = WINDOW_MANAGER:CreateControl("FurysGuildToolset_GuildMailAny", parent, CT_CONTROL)
    local ui = { root = root }
    self.ui = ui
    local subjectHead = Label("$(parent)SubjectHead", root, GetString(SI_FURYSGUILDTOOLSET_SUBJECT_2), T.FONT_HEADER, T.BLUE)
    subjectHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    ui.subjectBack,
        ui.subject = EditBox("$(parent)Subject", root, false, MAIL_MAX_SUBJECT_CHARACTERS,
            GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_S_SUBJECT))
    ui.subjectBack:SetHeight(30)
    ui.subjectBack:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 30)
    ui.subjectBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 30)
    ui.subject:SetHandler("OnTextChanged", function(control) self:SV().subject = control:GetText() end)
    local bodyHead = Label("$(parent)BodyHead", root, GetString(SI_FURYSGUILDTOOLSET_MESSAGE), T.FONT_HEADER, T.BLUE)
    bodyHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 80)
    ui.count = Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    ui.count:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 84)
    ui.bodyBack, ui.body = EditBox("$(parent)Body", root, true, BODY_BOX_CHARS,
        string.format(GetString(SI_FURYSGUILDTOOLSET_THE_TEXT_OF_THE_GUILD_MAIL_HOLDS), MAIL_MAX_BODY_CHARACTERS))
    ui.bodyBack:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 110)
    ui.bodyBack:SetAnchor(BOTTOMRIGHT, root, BOTTOMRIGHT, 0, -6)
    ui.body:SetHandler("OnTextChanged", function(control)
        self:SV().body = control:GetText()
        self:Count()
    end)
    ui.done = true
    return ui
end

function GM:Count()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local n = ZoUTF8StringLength(ui.body:GetText())
    if n > MAIL_MAX_BODY_CHARACTERS then
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_X_TOO_LONG), n, MAIL_MAX_BODY_CHARACTERS))
    else
        ui.count:SetText(string.format(GetString(SI_FURYSGUILDTOOLSET_OK_2), n, MAIL_MAX_BODY_CHARACTERS))
    end
end

function GM:FillBoxes()
    local ui = self.ui
    if not (ui and ui.done) then return end
    local m = self:SV()
    if ui.subject:GetText() ~= (m.subject or "") then ui.subject:SetText(m.subject or "") end
    if ui.body:GetText() ~= (m.body or "") then ui.body:SetText(m.body or "") end
    self:Count()
end

function GM:RefreshPanel()
    self:FillBoxes()
end

function GM:PanelShown(shown, area)
    if not shown then
        if self.ui then self.ui.root:SetHidden(true) end
        return false
    end
    local ui = self.ui or self:BuildPanel(area:GetParent())
    if not ui.done then ui.root:SetHidden(true) return false end
    ui.root:ClearAnchors()
    ui.root:SetAnchor(TOPLEFT, area, TOPLEFT, 0, 4)
    ui.root:SetAnchor(BOTTOMRIGHT, area, BOTTOMRIGHT, 0, 0)
    ui.root:SetHidden(false)
    self:FillBoxes()
    return true
end
