-- Officer actions: the one window that confirms Kick, Kick and blacklist, and Blacklist, with its mail. See Actions.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Actions = GT.Actions
local I = Actions.inner
local BLACKLIST_NOTE_MAX, Need, NeedMember = I.BLACKLIST_NOTE_MAX, I.Need, I.NeedMember

-- Kick / blacklist window
-- Kick, Kick and blacklist and Blacklist all go through one confirm window.

local MAIL_BODY_MAX = 700
local removeJob
local removeDialogReady = false

local function MemberTexts(guildId)
    return GT:GetModule("members"):G(guildId)
end

-- Blacklist notes made by this addon start with "FGMT: ". The mail drops that prefix.
local function MailReason(reason)
    local text = (reason or ""):gsub("^FGMT:%s*", "")
    text = zo_strtrim(text)
    return (text:gsub("^%l", string.upper))
end

-- Subject and body of the mail for this kick or blacklist, or nil when there is none.
function Actions.GetRemovalMail(job, reason)
    local g = MemberTexts(job.guildId)
    local guild = U.GuildName(job.guildId)
    local subject, body
    if job.blacklist then
        subject = zo_strformat(g.blacklistSubject, job.name, guild, MailReason(reason))
        body = zo_strformat(g.blacklistText, job.name, guild, MailReason(reason))
    elseif job.inactive then
        local days, limit = tostring(job.inactive.days), tostring(job.inactive.limitDays)
        subject = zo_strformat(g.kickSubject, job.name, guild, days, limit)
        body = zo_strformat(g.kickText, job.name, guild, days, limit)
    else
        return nil
    end
    return subject, LibFury.Cut(body, MAIL_BODY_MAX)
end

local function CurrentReason()
    if not removeJob or not removeJob.blacklist then return "" end
    return zo_strtrim(FurysGuildToolset_RemoveDialogReasonBox:GetText())
end

local function MailTip()
    local job = removeJob
    if not job then return nil end
    local subject, body = Actions.GetRemovalMail(job, CurrentReason())
    local lines = {
        job.sendMail and (GetString(SI_FURYSGUILDTOOLSET_THIS_MAIL_IS_SENT_AFTER_YOU))
            or GetString(SI_FURYSGUILDTOOLSET_NO_MAIL_WILL_BE_SENT_CLICK),
        GetString(SI_FURYSGUILDTOOLSET_CHANGE_THE_TEXT_IN_SETTINGS_RULES),
        "",
        GetString(SI_FURYSGUILDTOOLSET_TO) .. job.name,
        GetString(SI_FURYSGUILDTOOLSET_SUBJECT) .. (subject or ""),
        "",
        body or "",
    }
    return table.concat(lines, "\n")
end

local function SetMailButtonText()
    FurysGuildToolset_RemoveDialogMail:SetText(removeJob.sendMail and (GetString(SI_FURYSGUILDTOOLSET_SEND_MAIL_YES))
        or GetString(SI_FURYSGUILDTOOLSET_SEND_MAIL_NO))
end

local function EnsureRemoveDialog()
    if removeDialogReady then return end
    removeDialogReady = true
    -- Registering with the scene manager makes Esc close the window and shows the mouse cursor.
    SCENE_MANAGER:RegisterTopLevel(FurysGuildToolset_RemoveDialog, false)
    FurysGuildToolset_RemoveDialog:SetHandler("OnHide", function() removeJob = nil; GT.Theme.HideTip() end)
    FurysGuildToolset_RemoveDialogReasonBox:SetMaxInputChars(BLACKLIST_NOTE_MAX)
    local R = GT.Report
    R.SetTip(FurysGuildToolset_RemoveDialogClose, GetString(SI_FURYSGUILDTOOLSET_CANCEL_ESC_NOTHING_IS_CHANGED))
    R.SetTip(FurysGuildToolset_RemoveDialogCancel, GetString(SI_FURYSGUILDTOOLSET_CLOSES_THIS_WINDOW_NOTHING_IS_CHANGED))
    R.SetTip(FurysGuildToolset_RemoveDialogConfirm, function()
        if not removeJob then return nil end
        local parts = {}
        if removeJob.kick then
            parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_REMOVES_THEM_FROM_THE_GUILD)
        end
        if removeJob.blacklist then
            parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_ADDS_THEM_TO_THE_GUILD_BLACKLIST)
        end
        if removeJob.canMail and removeJob.sendMail then
            parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SENDS_THEM_THE_MAIL_HOVER_SEND)
        end
        return string.format(GetString(SI_FURYSGUILDTOOLSET_DOES_IT_NOW_LIST), table.concat(parts, GetString(SI_FURYSGUILDTOOLSET_THEN)))
    end)
    R.SetTip(FurysGuildToolset_RemoveDialogMail, MailTip)
    R.SetTip(FurysGuildToolset_RemoveDialogReasonBox, GetString(SI_FURYSGUILDTOOLSET_WHAT_THEY_DID_IT_BECOMES_THEIR))
end

local function LayoutRemoveDialog()
    local job = removeJob
    local c = FurysGuildToolset_RemoveDialog
    FurysGuildToolset_RemoveDialogReasonLabel:SetHidden(not job.blacklist)
    FurysGuildToolset_RemoveDialogReason:SetHidden(not job.blacklist)
    FurysGuildToolset_RemoveDialogMail:SetHidden(not job.canMail)
    local last = job.blacklist and FurysGuildToolset_RemoveDialogReason or FurysGuildToolset_RemoveDialogBody
    FurysGuildToolset_RemoveDialogMail:ClearAnchors()
    FurysGuildToolset_RemoveDialogMail:SetAnchor(TOPLEFT, last, BOTTOMLEFT, 0, 18)
    FurysGuildToolset_RemoveDialogCancel:ClearAnchors()
    FurysGuildToolset_RemoveDialogCancel:SetAnchor(TOPRIGHT, last, BOTTOMRIGHT, 0, 18)
    local height = 18 + FurysGuildToolset_RemoveDialogTitle:GetTextHeight() + 12 + FurysGuildToolset_RemoveDialogBody:GetTextHeight()
    if job.blacklist then
        height = height + 12 + FurysGuildToolset_RemoveDialogReasonLabel:GetTextHeight(
            ) + 4 + FurysGuildToolset_RemoveDialogReason:GetHeight()
    end
    c:SetHeight(height + 18 + 30 + 22)
end

-- job = { guildId, name, kick = bool, blacklist = bool, reason = prefill text,
--         inactive = { days, limitDays } for a kick from the Inactive tab, onDone = fn }
function Actions.ConfirmRemove(job)
    if job.kick then
        if not NeedMember(job.guildId, job.name) then return end
        if not Need(job.guildId, GUILD_PERMISSION_REMOVE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_REMOVE_MEMBERS) then
            return
        end
    end
    if job.blacklist
            and not Need(job.guildId, GUILD_PERMISSION_MANAGE_BLACKLIST, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE_THE_BLACKLIST) then
        return
    end
    EnsureRemoveDialog()
    local g = MemberTexts(job.guildId)
    local guild = U.GuildName(job.guildId)
    job.canMail = job.blacklist or job.inactive ~= nil
    if job.blacklist then job.sendMail = g.blacklistMail
    elseif job.inactive then job.sendMail = g.kickMail
    else job.sendMail = false end
    removeJob = job

    local title, body
    if job.kick and job.blacklist then
        title = GetString(SI_FURYSGUILDTOOLSET_KICK_AND_BLACKLIST)
        body = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM_AND_ADD_THEM_TO), job.name, guild)
    elseif job.kick then
        title = job.inactive and (GetString(SI_FURYSGUILDTOOLSET_KICK_FOR_INACTIVITY)) or GetString(SI_FURYSGUILDTOOLSET_KICK_MEMBER)
        body = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_REMOVE_FROM), job.name, guild)
        if job.inactive then
            body = body .. zo_strformat(GetString(SI_FURYSGUILDTOOLSET_THEY_HAVE_BEEN_OFFLINE_DAYS_AND),
                tostring(job.inactive.days), tostring(job.inactive.limitDays))
        end
    else
        title = GetString(SI_GUILD_RECRUITMENT_CATEGORY_BLACKLIST)
        body = zo_strformat(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_THE_BLACKLIST), job.name, guild)
    end
    if job.kick then body = body .. Actions.NoteWarning(job.guildId, job.name) end
    if job.canMail then
        body = body .. "\n\n" .. (job.blacklist and (GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_TELLS_THEM_THE_REASON))
            or GetString(SI_FURYSGUILDTOOLSET_THE_MAIL_TELLS_THEM_WHY_AND))
    end
    FurysGuildToolset_RemoveDialogTitle:SetText(title)
    FurysGuildToolset_RemoveDialogBody:SetText(body)
    FurysGuildToolset_RemoveDialogReasonBox:SetText(job.reason or "")
    SetMailButtonText()
    LayoutRemoveDialog()
    U.ShowOnTop(FurysGuildToolset_RemoveDialog)
end

function Actions.CloseRemoveDialog()
    SCENE_MANAGER:HideTopLevel(FurysGuildToolset_RemoveDialog)
end

function Actions.ToggleRemoveMail()
    if not removeJob then return end
    removeJob.sendMail = not removeJob.sendMail
    SetMailButtonText()
    GT.Report.ShowTip(FurysGuildToolset_RemoveDialogMail, MailTip())
end

function Actions.SendRemovalMail(job, reason)
    local subject, body = Actions.GetRemovalMail(job, reason)
    if not subject then return end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_MAILING), job.name, subject)
    Actions.SendMailNow(job.name, subject, body, function(ok, why)
        if ok then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_MAIL_SENT_TO), job.name)
        else
            U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_MAIL_MAIL_THEM_YOURSELF), job.name, why or "unknown")
        end
    end)
end

function Actions.ConfirmRemoveDialog()
    local job = removeJob
    if not job then return end
    local reason = CurrentReason()
    if job.blacklist and job.sendMail and MailReason(reason) == "" then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_TYPE_THE_REASON_FIRST_IT_GOES))
        return
    end
    Actions.CloseRemoveDialog()
    if job.kick then
        if not NeedMember(job.guildId, job.name) then return end
        GuildRemove(job.guildId, job.name)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_REMOVED_FROM), job.name, U.GuildName(job.guildId))
    end
    if job.blacklist and not Actions.Blacklist(job.guildId, job.name, reason) then
        if job.kick and job.onDone then job.onDone(reason) end
        return
    end
    if job.canMail and job.sendMail then Actions.SendRemovalMail(job, reason) end
    if job.onDone then job.onDone(reason) end
end

-- Kick (and blacklist). inactive = { days, limitDays } when kicking from the Inactive tab.
function Actions.Kick(guildId, displayName, alsoBlacklist, note, onDone, inactive)
    Actions.ConfirmRemove({ guildId = guildId, name = displayName, kick = true, blacklist = alsoBlacklist,
        reason = note, inactive = inactive, onDone = onDone })
end

-- Blacklist someone (they may have left already). onDone(reason) after it worked.
function Actions.ConfirmBlacklist(guildId, displayName, note, onDone)
    Actions.ConfirmRemove({ guildId = guildId, name = displayName, blacklist = true, reason = note, onDone = onDone })
end

-- Blacklist without the window, for "Blacklist all new" (that list was confirmed once).
-- Mails each person their reason when the guild's blacklist mail is on.
function Actions.BlacklistAndMail(guildId, displayName, note)
    if not Actions.Blacklist(guildId, displayName, note) then return false end
    if MemberTexts(guildId).blacklistMail and MailReason(note) ~= "" then
        Actions.SendRemovalMail({ guildId = guildId, name = displayName, blacklist = true }, note)
    end
    return true
end
