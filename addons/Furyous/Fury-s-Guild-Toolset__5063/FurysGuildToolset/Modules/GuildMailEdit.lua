-- Edit a guild mail that is out. The game can't change a sent guild mail, so Edit opens it in the
-- Create a new message view and Replace sends the changed text as a new mail and deletes the old one.

local GT = FurysGuildToolset
local U = GT.Util
local GM = GT.GuildMail

-- The mail being edited is saved with the draft (GM:SV().edit), so a reload in between loses nothing:
-- { id = old mail's id as text, guildId =, subject =, body =, ranks = names }. kept = the unsent
-- draft that was in the boxes before.

local function RankPick(rankIds)
    if #rankIds == 0 then return nil end
    local pick = {}
    for _, id in ipairs(rankIds) do pick[id] = true end
    return pick
end

local function OpenView(view)
    GT.sv.mailView = view
    GM:FillBoxes()
    GT.Report:Refresh()
end

local function EndEdit()
    local m = GM:SV()
    m.subject, m.body = m.kept.subject, m.kept.body
    m.ranks[tostring(m.edit.guildId)] = m.kept.ranks
    m.edit, m.kept = nil, nil
end

local function Changed()
    local m, edit = GM:SV(), GM:SV().edit
    local _, rankNames = GM:RankIds(edit.guildId)
    return m.subject ~= edit.subject or m.body ~= edit.body or rankNames ~= edit.ranks
end

-- Runs fn once no mail is being edited: asks first when that throws changes away.
function GM:LeaveEdit(fn)
    if not self:SV().edit then return fn() end
    if self.busy then U.Print(GetString(SI_FURYSGUILDTOOLSET_STILL_WAITING_FOR_THE_GAME_S_3)) return end
    local function Leave()
        EndEdit()
        fn()
    end
    if not Changed() then return Leave() end
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_CR_UNSAVED), GetString(SI_FURYSGUILDTOOLSET_CR_UNSAVED_ASK),
        GetString(SI_FURYSGUILDTOOLSET_CR_THROW_AWAY), Leave)
end

function GM:StartEdit(guildId, mail)
    local id = Id64ToString(mail.id)
    local current = self:SV().edit
    if current and current.id == id then return OpenView("any") end
    self:LeaveEdit(function()
        local m, key = self:SV(), tostring(guildId)
        m.kept = { subject = m.subject, body = m.body, ranks = m.ranks[key] }
        m.subject, m.body, m.ranks[key] = mail.subject, mail.body, RankPick(mail.rankIds)
        local _, rankNames = self:RankIds(guildId)
        m.edit = { id = id, guildId = guildId, subject = mail.subject, body = mail.body, ranks = rankNames }
        OpenView("any")
    end)
end

-- The old mail's id, or nil when it is gone (deleted, or its 14 days are over).
local function OldId(edit)
    local id = StringToId64(edit.id)
    return IsValidGuildMail(id) and id or nil
end

-- The weekly events mail knows its last mail by its text and id, so it can delete it before the next one.
local function UpdateWeekly(edit, subject, body)
    local sent = GT.Events:MailSV().sent[tostring(edit.guildId)]
    if sent and sent.id == edit.id then
        sent.subject, sent.body, sent.at, sent.id = subject, body, GetTimeStamp(), nil
    end
end

-- The new mail is out: the edit is over, whatever becomes of the old one.
local function Finish(text)
    local m = GM:SV()
    UpdateWeekly(m.edit, m.subject, m.body)
    EndEdit()
    GT.sv.mailView = "active"
    GM:FillBoxes()
    GM:Done(text)
end

local function DeleteOld(edit)
    local guild, old = U.GuildName(edit.guildId), OldId(edit)
    if not old then return Finish(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACED), guild)) end
    GM:RequestDelete(old, function(ok, reason)
        if ok then
            Finish(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACED), guild))
        else
            Finish(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACED_OLD_LEFT), guild, reason))
        end
    end)
end

-- failText: the chat line when the new mail doesn't go out; the text stays in the boxes.
local function SendNew(edit, onSent, failText)
    local m = GM:SV()
    GM:RequestSend(edit.guildId, m.subject, m.body, function(ok, reason)
        if ok then return onSent() end
        GM:Done(string.format(GetString(failText), reason))
    end)
end

-- With a free slot the new mail goes out first, so a refused one leaves the old mail in place. With
-- all slots in use the old one has to go first.
local function Replace()
    local m = GM:SV()
    local edit = m.edit
    local old = OldId(edit)
    if GM:AlreadyOut(edit.guildId, m.subject, m.body, old) then
        DeleteOld(edit)   -- the game never answered about the new mail, but it did go out
    elseif old and GetNumActiveGuildMailsForGuild(edit.guildId) >= MAX_GUILD_MAIL_PER_GUILD then
        GM:RequestDelete(old, function(ok, reason)
            if not ok then
                GM:Done(string.format(GetString(SI_FURYSGUILDTOOLSET_THE_GUILD_MAIL_WASN_T_DELETED_REASON), reason))
                return
            end
            SendNew(edit, function() Finish(string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACED), U.GuildName(edit.guildId))) end,
                SI_FURYSGUILDTOOLSET_MAIL_NOT_SENT_OLD_GONE)
        end)
    else
        SendNew(edit, function() DeleteOld(edit) end, SI_FURYSGUILDTOOLSET_MAIL_NOT_SENT_OLD_STAYS)
    end
end

local function EditProblem(edit)
    local m = GM:SV()
    local old = OldId(edit)
    if old and not Changed() then return GetString(SI_FURYSGUILDTOOLSET_MAIL_NOTHING_CHANGED) end
    -- Out already, only the answer got lost: Replace just clears the old one away.
    if not GM.busy and GM:AlreadyOut(edit.guildId, m.subject, m.body, old) then return nil end
    return GM:Problem(edit.guildId, m.subject, m.body, old)
end

function GM:AskReplace()
    local m = self:SV()
    local edit = m.edit
    local problem = EditProblem(edit)
    if problem then U.Print(problem) return end
    local _, rankNames = self:RankIds(edit.guildId)
    GT.Theme.Confirm(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACE_TITLE),
        string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACE_ASK), U.GuildName(edit.guildId), rankNames, m.subject),
        GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACE), function()
            if m.edit == edit and not EditProblem(edit) then Replace() end
        end)
end

function GM:EditFooter()
    return {
        self:ViewButton(),
        self:RankButton(self:SV().edit.guildId),
        { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_CANCEL_EDIT), tip = GetString(SI_FURYSGUILDTOOLSET_MAIL_CANCEL_EDIT_TIP),
          fn = function() self:LeaveEdit(function() OpenView("active") end) end },
        { label = GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACE), main = true, width = 170,
          tip = GetString(SI_FURYSGUILDTOOLSET_MAIL_REPLACE_TIP), fn = function() self:AskReplace() end },
    }
end

function GM:EditSummary()
    local edit = self:SV().edit
    local text = string.format(GetString(SI_FURYSGUILDTOOLSET_MAIL_EDITING), U.GuildName(edit.guildId), edit.subject)
    if self.busy then text = text .. "  " .. GetString(SI_FURYSGUILDTOOLSET_SENDING) end
    return text
end
