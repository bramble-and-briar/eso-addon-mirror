-- Guild mail: Active mails and Create a new message (2026.12.17.05, Albert G5/G6: "everything the game's
-- guild screens do"). The Communications tab's Guild mail section gets a View drop-down:
--   Active mails    every guild mail still out in the guild, by anyone: who sent it, to which
--                   ranks, when it runs out. Right-click to read it, copy it or delete it.
--   Create a new message     write any guild mail: subject, text with a count, ranks, Send (asks first).
--   Weekly events   the weekly events mail (Modules/EventsMail.lua), as before.
-- The guild picked is the same one in all three (GT.Events:MailGuild).
-- Game calls (public, ESOUI API list): RequestSendGuildMail(guildId, subject, body, rankId...),
-- RequestDeleteGuildMail(id), GetNextValidGuildMailIdForGuild, GetGuildMailItemInfo,
-- GetGuildMailTargetRanks, GetNumActiveGuildMailsForGuild, MAX_GUILD_MAIL_PER_GUILD,
-- EVENT_CREATE_GUILD_MAIL_RESULT, EVENT_DELETE_GUILD_MAIL_RESULT. Both need the "Manage Guild
-- Mail" rank permission, as in the game.

local GT = FurysGuildToolset
local U = GT.Util

local GM = {}
GT.GuildMail = GM

local SEND_EVENT = "FurysGuildToolset_GuildMailSend"
local DELETE_EVENT = "FurysGuildToolset_GuildMailDelete"
local ANSWER_WAIT_MS = 15000
local BODY_BOX_CHARS = 2000   -- the box takes more than a mail does, so the counter can say "too long"

GM.VIEWS = {
    { id = "active", label = "Active mails", tip = "Every guild mail still out in the guild, by anyone: who sent it, to which ranks and when it runs out. Right-click one to read, copy or delete it." },
    { id = "any", label = "Create a new message", tip = "Write any guild mail: a subject, the text and the ranks that get it. Send asks first." },
    { id = "weekly", label = "Weekly events", tip = "The week's events from the sesh calendar as one guild mail, with a template per guild and a reminder." },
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
    if text == "" then text = "the game said no (" .. tostring(result) .. ")" end
    return text
end

-- The View drop-down, first in the footer of every Guild mail view.
function GM:ViewButton()
    return GT.Report.ChoiceButton("View: ", self.VIEWS, self:View(),
        "Pick what to show: Active mails (every guild mail still out), Create a new message (write your own guild mail) or Weekly events (the sesh calendar mail).",
        function(id) GT.sv.mailView = id end)
end

-- The Guild drop-down, shared with the Weekly events mail.
function GM:GuildButton()
    local guildId = GT.Events:MailGuild()
    local guilds = {}
    for _, id in ipairs(U.GetGuildIds()) do
        local name = U.GuildName(id)
        guilds[#guilds + 1] = { id = id, label = name, text = CanMail(id) and name or ("|c8A86B0" .. name .. " (no guild mail permission)|r") }
    end
    table.sort(guilds, function(a, b) return zo_strlower(a.label) < zo_strlower(b.label) end)
    if #guilds == 0 then return nil end
    return GT.Report.ChoiceButton("Guild: ", guilds, guildId,
        "The guild whose guild mail you see or send. Guilds where your rank can't send or delete guild mail are dimmed.",
        function(id) GT.Events:MailSV().guild = id; GT.Events:MailRefreshPanel(); self:RefreshPanel() end)
end

-- Active mails -------------------------------------------------------------------------------------

GM.COLUMNS = {
    { title = "Subject", width = 320, tip = "Hover a row to read the mail." },
    { title = "To ranks", width = 220, tip = "The ranks that got it. All ranks when no rank was picked." },
    { title = "Sent by", width = 180 },
    { title = "Sent", width = 130 },
    { title = "Runs out", width = 120, tip = "Guild mail lasts 14 days, then the game takes it away." },
}

function GM:Mails(guildId)
    local list = {}
    if not guildId then return list end
    local id = GetNextValidGuildMailIdForGuild(guildId, nil)
    while id do
        local _, subject, body, _, expiresSecs, ageSecs, sender = GetGuildMailItemInfo(id)
        local names = {}
        for _, rankId in ipairs({ GetGuildMailTargetRanks(id) }) do
            local index = GetGuildRankIndex(guildId, rankId)
            if index then names[#names + 1] = GetFinalGuildRankName(guildId, index) end
        end
        list[#list + 1] = { id = id, subject = subject or "", body = body or "", sender = sender or "",
            ranks = #names > 0 and table.concat(names, ", ") or "All ranks", age = ageSecs or 0, left = expiresSecs or 0 }
        id = GetNextValidGuildMailIdForGuild(guildId, id)
    end
    table.sort(list, function(a, b) return a.age < b.age end)   -- newest first
    return list
end

local function Shown(text)
    return zo_strtrim(tostring(text or "")) ~= "" and (text .. "|r") or "|c8A86B0(no subject)|r"
end

function GM:ActiveRows()
    local guildId = GT.Events:MailGuild()
    local rows = {}
    local now = GetTimeStamp()
    for _, mail in ipairs(self:Mails(guildId)) do
        local items = {
            { label = "Read the whole mail", tip = "Shows the mail in a small window, selected, so you can read it or press Ctrl+C to copy it.",
              fn = function() GT.Report:ShowCopy((mail.subject ~= "" and (mail.subject .. "\n\n") or "") .. mail.body) end },
            { label = "Copy into a new message", tip = "Puts this subject and text in View: Create a new message, to change and send again.",
              fn = function() self:CopyIntoDraft(mail) end },
        }
        if CanMail(guildId) then
            items[#items + 1] = { label = "Delete mail (asks first)", divider = true,
                tip = "Deletes this guild mail for everyone in " .. U.GuildName(guildId) .. ", like the game's Guild Mail screen.",
                fn = function() self:AskDelete(guildId, mail) end }
        end
        local sender = mail.sender ~= "" and ZO_FormatUserFacingDisplayName(mail.sender) or "?"
        rows[#rows + 1] = GT.Report.AddMenu({
            cells = { Shown(mail.subject), mail.ranks, sender, U.FormatAgo(now - mail.age), "in " .. U.FormatDuration(mail.left) },
            sortKeys = { [4] = -mail.age, [5] = mail.left },
            tooltip = Shown(mail.subject) .. "\n" .. mail.body .. "|r",
        }, items)
    end
    return rows
end

function GM:ActiveSummary()
    local guildId = GT.Events:MailGuild()
    if not guildId then return "You're not in a guild." end
    local text = string.format("%s: %d of %d guild mails in use.", U.GuildName(guildId), GetNumActiveGuildMailsForGuild(guildId), MAX_GUILD_MAIL_PER_GUILD)
    if not CanMail(guildId) then text = text .. " |cFFA45CYour rank can't send or delete guild mail here.|r" end
    if self.busy then text = text .. " |cFFC857Waiting for the game...|r" end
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
        if self.busy == job then self:Done("No answer from the game about the guild mail. Check Guild > Guild Mail.") end
    end, ANSWER_WAIT_MS)
end

function GM:AskDelete(guildId, mail)
    if self.busy then U.Print("Still waiting for the game's answer about the last guild mail.") return end
    GT.Theme.Confirm("Delete guild mail?", string.format("Delete this guild mail in %s for everyone?\n\nSubject: %s\nSent by: %s",
        U.GuildName(guildId), Shown(mail.subject), ZO_FormatUserFacingDisplayName(mail.sender)), "Delete", function()
        if not IsValidGuildMail(mail.id) then U.Print("That guild mail is already gone.") GT.Report:RefreshIfShown() return end
        local job = { delete = true }
        self:Wait(job)
        EVENT_MANAGER:RegisterForEvent(DELETE_EVENT, EVENT_DELETE_GUILD_MAIL_RESULT, function(_, result)
            if self.busy ~= job then return end
            if result == GUILD_MAIL_RESULT_SUCCESS then
                self:Done("Guild mail deleted in " .. U.GuildName(guildId) .. ".")
            else
                self:Done("The guild mail wasn't deleted: " .. ResultText(result))
            end
        end)
        RequestDeleteGuildMail(mail.id)
    end)
end

function GM:ActiveFooter()
    local footer = { self:ViewButton() }
    local guild = self:GuildButton()
    if guild then footer[#footer + 1] = guild end
    footer[#footer + 1] = { label = "Create a new message", tip = "Opens View: Create a new message, to write a guild mail of your own.",
        fn = function() GT.sv.mailView = "any"; GT.Report:Refresh() end }
    return footer
end

-- Create a new message --------------------------------------------------------------------------------------

function GM:Ranks(guildId)
    local m = self:SV()
    return GT.Theme.CleanPick(GT.Events:RankChoices(guildId), m.ranks[tostring(guildId or 0)] or "all", "all")
end

function GM:RankIds(guildId)
    local value = self:Ranks(guildId)
    if type(value) ~= "table" then return {}, "all ranks" end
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
    local m = self:SV()
    m.subject, m.body = mail.subject, mail.body
    GT.sv.mailView = "any"
    self:FillBoxes()
    GT.Report:Refresh()
end

function GM:Problem(guildId, subject, body)
    if not guildId then return "You're not in a guild." end
    if not CanMail(guildId) then return string.format("Your rank in %s can't send guild mail (the Manage Guild Mail permission).", U.GuildName(guildId)) end
    if zo_strtrim(subject) == "" then return "Write a subject first." end
    if zo_strtrim(body) == "" then return "Write the mail first." end
    if ZoUTF8StringLength(subject) > MAIL_MAX_SUBJECT_CHARACTERS then
        return string.format("The subject is too long (%d of %d characters).", ZoUTF8StringLength(subject), MAIL_MAX_SUBJECT_CHARACTERS)
    end
    if ZoUTF8StringLength(body) > MAIL_MAX_BODY_CHARACTERS then
        return string.format("The mail is too long (%d of %d characters).", ZoUTF8StringLength(body), MAIL_MAX_BODY_CHARACTERS)
    end
    if GetNumActiveGuildMailsForGuild(guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        return string.format("%s already has %d guild mails, the most it can have. Delete one in View: Active mails first.", U.GuildName(guildId), MAX_GUILD_MAIL_PER_GUILD)
    end
    if self.busy or GT.Events.mailBusy then return "Still waiting for the game's answer about the last guild mail." end
    return nil
end

function GM:AskSend()
    local guildId = GT.Events:MailGuild()
    local m = self:SV()
    local subject, body = m.subject or "", m.body or ""
    local problem = self:Problem(guildId, subject, body)
    if problem then U.Print(problem) return end
    local _, rankNames = self:RankIds(guildId)
    GT.Theme.Confirm("Send guild mail?", string.format("To: %s, %s\nSubject: %s|r\n\n%s|r", U.GuildName(guildId), rankNames, subject, body), "Send", function()
        if self:Problem(guildId, subject, body) then return end
        local rankIds, names = self:RankIds(guildId)
        local job = { send = true }
        self:Wait(job)
        EVENT_MANAGER:RegisterForEvent(SEND_EVENT, EVENT_CREATE_GUILD_MAIL_RESULT, function(_, result)
            if self.busy ~= job then return end
            if result == GUILD_MAIL_RESULT_SUCCESS then
                m.subject, m.body = "", ""
                self:FillBoxes()
                self:Done(string.format("Guild mail sent to %s (%s).", U.GuildName(guildId), names))
            else
                self:Done("The guild mail wasn't sent: " .. ResultText(result))
            end
        end)
        RequestSendGuildMail(guildId, subject, body, unpack(rankIds))
    end)
end

function GM:AnyFooter()
    local m = self:SV()
    local guildId = GT.Events:MailGuild()
    local footer = { self:ViewButton() }
    local guild = self:GuildButton()
    if guild then
        footer[#footer + 1] = guild
        footer[#footer + 1] = GT.Report.ChoiceButton("Ranks: ", GT.Events:RankChoices(guildId), self:Ranks(guildId),
            "Who gets the mail: All ranks, or only the ranks you tick (like the game's Guild Mail screen). Remembered for each guild.",
            function(value) m.ranks[tostring(guildId)] = value end, true)
    end
    footer[#footer + 1] = { label = "Clear", width = 90, tip = "Empties the subject and the text.",
        fn = function() m.subject, m.body = "", ""; self:FillBoxes() end }
    footer[#footer + 1] = { label = "Send guild mail", width = 170, main = true,
        tip = "Asks first, then sends the mail to the guild and ranks picked, with the game's guild mail. A guild can have 5 guild mails at a time; each lasts 14 days.",
        fn = function() self:AskSend() end }
    return footer
end

function GM:AnySummary()
    local guildId = GT.Events:MailGuild()
    if not guildId then return "You're not in a guild." end
    local parts = {}
    if CanMail(guildId) then
        parts[#parts + 1] = "|c5EE6A0OK:|r you can send guild mail in " .. U.GuildName(guildId) .. "."
    else
        parts[#parts + 1] = "|cFFA45CNo permission:|r your rank can't send guild mail in " .. U.GuildName(guildId) .. "."
    end
    parts[#parts + 1] = string.format("Guild mails: %d of %d.", GetNumActiveGuildMailsForGuild(guildId), MAX_GUILD_MAIL_PER_GUILD)
    if self.busy then parts[#parts + 1] = "|cFFC857Sending...|r" end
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
    local back = WINDOW_MANAGER:CreateControlFromVirtual(name, parent, multi and "ZO_MultiLineEditBackdrop_Keyboard" or "ZO_SingleLineEditBackdrop_Keyboard")
    local edit = WINDOW_MANAGER:CreateControlFromVirtual(name .. "Box", back, multi and "ZO_DefaultEditMultiLineForBackdrop" or "ZO_DefaultEditForBackdrop")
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
    local subjectHead = Label("$(parent)SubjectHead", root, "Subject", T.FONT_HEADER, T.BLUE)
    subjectHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 0)
    ui.subjectBack, ui.subject = EditBox("$(parent)Subject", root, false, MAIL_MAX_SUBJECT_CHARACTERS, "The mail's subject.")
    ui.subjectBack:SetHeight(30)
    ui.subjectBack:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 30)
    ui.subjectBack:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 30)
    ui.subject:SetHandler("OnTextChanged", function(control) self:SV().subject = control:GetText() end)
    local bodyHead = Label("$(parent)BodyHead", root, "Message", T.FONT_HEADER, T.BLUE)
    bodyHead:SetAnchor(TOPLEFT, root, TOPLEFT, 0, 80)
    ui.count = Label("$(parent)Count", root, "", T.FONT_SMALL, T.SUB)
    ui.count:SetAnchor(TOPRIGHT, root, TOPRIGHT, 0, 84)
    ui.bodyBack, ui.body = EditBox("$(parent)Body", root, true, BODY_BOX_CHARS,
        "The text of the guild mail. A guild mail holds " .. MAIL_MAX_BODY_CHARACTERS .. " characters.")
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
        ui.count:SetText(string.format("|cFF6B86X too long: %d / %d|r", n, MAIL_MAX_BODY_CHARACTERS))
    else
        ui.count:SetText(string.format("|c5EE6A0OK|r %d / %d", n, MAIL_MAX_BODY_CHARACTERS))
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
