-- Officer actions shared by every module. Nothing here runs without a click from the
-- player, and anything that changes the roster asks for confirmation first, except the
-- opt-in auto-demote and its mail (see below).
--
-- What the game allows an addon to do:
--   GuildDemote / GuildSetRank / GuildRemove / AddToGuildBlacklistByDisplayName are normal
--   (unprotected) API calls, gated only by your rank permissions. We still require a click
--   and a confirmation dialog so nothing happens by accident.
--   Chat: addons cannot send chat messages. We can only open the chat box with a whisper
--   pre-filled; you press Enter.
--   Mail: Warn and Demote open the compose window with recipient, subject and body filled
--   in; you press Send. The one exception is the opt-in "Send the demotion mail
--   automatically" setting: after an auto-demote it sends the mail in the background
--   (Actions.SendMailNow), which costs normal postage. Success is reported only when the
--   server confirms with EVENT_MAIL_SEND_SUCCESS. The kick and blacklist mails (opt-in,
--   per guild) are sent the same way, but only after you click Confirm in the kick window.
--   Raffle ticket confirmations (1.34.44, opt-in) go through the same queue: a batch only
--   after you click Send confirmations and confirm, or one by one if you chose Send automatically.
--   Auto-demote (also opt-in) is the one roster change made without a dialog.

local GT = FurysGuildToolset
local U = GT.Util
local Actions = {}
GT.Actions = Actions

local BLACKLIST_NOTE_MAX = 150

-- 1.31.3: the confirm pop-up is the shared one (LibFury), the same in every Fury addon.
function Actions.Confirm(title, body, onConfirm)
    GT.Theme.Confirm(title, body, nil, onConfirm)
end

-- A small box that asks for a whole number (1 or more), then calls onNumber(n). Used for
-- adding and removing raffle tickets by hand (1.29.0). Confirm stays greyed out until
-- something is typed; Cancel changes nothing.
local NUMBER_DIALOG = "FURYSGUILDTOOLSET_NUMBER"
local numberDialogRegistered = false

local function NumberEntered(dialog)
    local n = tonumber(ZO_Dialogs_GetEditBoxText(dialog))
    if n and n >= 1 then dialog.data.onNumber(math.floor(n)) end
end

local function EnsureNumberDialog()
    if numberDialogRegistered then return end
    numberDialogRegistered = true
    ZO_Dialogs_RegisterCustomDialog(NUMBER_DIALOG, {
        title = { text = "<<1>>" },
        mainText = { text = "<<1>>" },
        editBox = { defaultText = GetString(SI_FURYSGUILDTOOLSET_TYPE_A_NUMBER), maxInputCharacters = 5, textType = TEXT_TYPE_NUMERIC_UNSIGNED_INT },
        buttons = {
            { text = SI_DIALOG_CONFIRM, requiresTextInput = true, callback = NumberEntered },
            { text = SI_DIALOG_CANCEL },
        },
    })
end

function Actions.AskNumber(title, body, onNumber)
    EnsureNumberDialog()
    ZO_Dialogs_ShowDialog(NUMBER_DIALOG, { onNumber = onNumber }, {
        titleParams = { title },
        mainTextParams = { body },
    })
end

-- textId: the whole chat line for the missing permission ("Your rank in %s can't ...").
local function Need(guildId, permission, textId)
    if U.HasPermission(guildId, permission) then return true end
    U.Print(GetString(textId), U.GuildName(guildId))
    return false
end

local function NeedMember(guildId, displayName)
    if U.IsMember(guildId, displayName) then return true end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), displayName, U.GuildName(guildId))
    return false
end

-- 2026.12.17.02 (Albert: he kicked someone whose note said they were on vacation): a member's
-- guild note, trimmed, or "" when there is none. Every kick confirm shows it.
function Actions.MemberNote(guildId, displayName)
    local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not index then return "" end
    local _, note = GetGuildMemberInfo(guildId, index)
    note = zo_strtrim(note or "")
    if #note > 300 then note = note:sub(1, 300) .. "..." end
    return note
end

-- The warning line added to a kick confirm, or "" when they have no note.
function Actions.NoteWarning(guildId, displayName)
    local note = Actions.MemberNote(guildId, displayName)
    if note == "" then return "" end
    return GetString(SI_FURYSGUILDTOOLSET_THEY_HAVE_A_MEMBER_NOTE_READ) .. note
end

-- Fills the mail compose window. Works whether or not it's already open
-- (ComposeMailTo alone does nothing useful when the window is already showing).
local function FillMail(displayName, subject, body)
    MAIL_SEND.to:SetText(displayName)
    MAIL_SEND.subject:SetText(subject)
    MAIL_SEND.body:SetText(body)
end

-- method: "whisper" or "mail"
function Actions.Warn(displayName, subject, body, method)
    if method == "mail" then
        local reportWasOpen = FurysGuildToolset_Report and not FurysGuildToolset_Report:IsHidden()
        if SCENE_MANAGER:IsShowing("mailSend") then
            FillMail(displayName, subject, body)
        else
            MAIL_SEND:ComposeMailTo(displayName, subject)
            SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, function()
                FillMail(displayName, subject, body)
                -- Opening the mail scene can close the report window; bring it back.
                if reportWasOpen and FurysGuildToolset_Report:IsHidden() then GT.Report:Show() end
            end)
        end
        U.Print(GetString(SI_FURYSGUILDTOOLSET_MAIL_TO_IS_READY_REVIEW_IT), displayName)
    else
        StartChatInput(body, CHAT_CHANNEL_WHISPER, displayName)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_WHISPER_TO_IS_READY_IN_THE), displayName)
    end
end

-- targetRankIndex: nil or 0 demotes one step; otherwise sets that rank (larger = lower).
-- note: optional extra line for the confirm dialog (e.g. that a mail will open).
function Actions.Demote(guildId, displayName, targetRankIndex, onDone, note)
    if not NeedMember(guildId, displayName) then return end
    if not Need(guildId, GUILD_PERMISSION_DEMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DEMOTE_MEMBERS) then return end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local numRanks = GetNumGuildRanks(guildId)
    local useSetRank = targetRankIndex and targetRankIndex > 0 and targetRankIndex <= numRanks
    if useSetRank and currentRank and currentRank >= targetRankIndex then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_AT_OR_BELOW), displayName, GetFinalGuildRankName(guildId, targetRankIndex))
        return
    end
    -- the same two checks the automatic demote makes: nothing to demote means no "Demoted" line
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if currentRank and currentRank <= myRank then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_AT_OR_ABOVE_YOUR_RANK), displayName)
        return
    end
    if not useSetRank and currentRank and currentRank >= numRanks then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_AT_OR_BELOW), displayName, GetFinalGuildRankName(guildId, numRanks))
        return
    end
    local question = useSetRank and zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_IN_TO), displayName, U.GuildName(guildId), GetFinalGuildRankName(guildId, targetRankIndex))
        or zo_strformat(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_IN_ONE_RANK_LOWER), displayName, U.GuildName(guildId))
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_DEMOTE_MEMBER),
        question .. (note and ("\n\n" .. note) or ""),
        function()
            if useSetRank then
                GuildSetRank(guildId, displayName, targetRankIndex)
            else
                GuildDemote(guildId, displayName)
            end
            U.Print(GetString(SI_FURYSGUILDTOOLSET_DEMOTED_IN), displayName, U.GuildName(guildId))
            if onDone then onDone() end
        end)
end

-- Background mail for the opt-in auto-demote and automatic welcome mails (Albert chose to
-- send these automatically). The game only sends mail while the mailbox is open, so we open
-- it quietly, send, and close it. Waits while you're in combat or using the mail window yourself.
--
-- 1.31.0 (Albert): other addons work the mailbox too (Writ Crafter loots hireling mails as soon
-- as a mailbox opens), and a send made while they take items can get no answer from the server.
-- So the queue waits until the mailbox is closed and no mail has moved for a few seconds,
-- waits again after the mailbox opens, closes it only when the others are done, and tries
-- each mail up to 3 times, a while apart, before it reports a failure.
-- onResult(true) on success, onResult(false, reason) on failure (after the last try).
local mailQueue, mailBusy = {}, false
local MAIL_TIMEOUT_MS = 15000
local MAIL_TRIES = 3
local MAIL_RETRY_MS = { 30000, 60000 }   -- wait before the 2nd and the 3rd try
local MAIL_QUIET_MS = 5000               -- no mail moved for this long = other addons are done
local MAIL_MAX_WAIT_MS = 120000          -- never wait longer than this for others
local MAIL_POLL_MS = 1000

-- 1.34.46: failures that another try can't fix (Albert: a raffle confirmation to his own
-- account retried "You cannot send mail to yourself."). These end the job at once.
local MAIL_FINAL = {}
for _, name in ipairs({ "MAIL_SEND_RESULT_CANT_SEND_TO_SELF", "MAIL_SEND_RESULT_RECIPIENT_NOT_FOUND",
        "MAIL_SEND_RESULT_FAIL_INVALID_NAME", "MAIL_SEND_RESULT_FAIL_IGNORED", "MAIL_SEND_RESULT_FAIL_BLANK_MAIL",
        "MAIL_SEND_RESULT_FAIL_MAILBOX_FULL", "MAIL_SEND_RESULT_NOT_ENOUGH_MONEY" }) do
    local code = _G[name]
    if code then MAIL_FINAL[code] = true end
end

local mailboxOpen = nil                  -- nil, "ours" or "other"
local ourOpenPending = nil               -- function to call when the mailbox we asked for opens
local lastMailActivity = 0

local function Now() return GetGameTimeMilliseconds() end
local function MailQuiet() return Now() - lastMailActivity >= MAIL_QUIET_MS end
local function MarkMailActivity() lastMailActivity = Now() end

-- Calls fn once no mail has moved for MAIL_QUIET_MS, or after maxMs at the latest.
local function WhenMailQuiet(fn, maxMs)
    local started = Now()
    local function check()
        if MailQuiet() or Now() - started >= maxMs then fn() else zo_callLater(check, MAIL_POLL_MS) end
    end
    check()
end

-- 2026.12.17.18 (Baertram): the other mail events are only watched while a mailbox is open.
local MAIL_MOVES = { EVENT_MAIL_INBOX_UPDATE, EVENT_MAIL_READABLE, EVENT_MAIL_REMOVED,
    EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS, EVENT_MAIL_TAKE_ATTACHED_MONEY_SUCCESS }

-- Called once from EVENT_ADD_ON_LOADED (FurysGuildToolset.lua).
function Actions.WatchMailbox()
    local ns = "FurysGuildToolset_MailWatch"
    EVENT_MANAGER:RegisterForEvent(ns, EVENT_MAIL_OPEN_MAILBOX, function()
        MarkMailActivity()
        EVENT_MANAGER:RegisterForEvent(ns, EVENT_MAIL_CLOSE_MAILBOX, function()
            mailboxOpen = nil
            MarkMailActivity()
            EVENT_MANAGER:UnregisterForEvent(ns, EVENT_MAIL_CLOSE_MAILBOX)
            for _, event in ipairs(MAIL_MOVES) do EVENT_MANAGER:UnregisterForEvent(ns, event) end
        end)
        for _, event in ipairs(MAIL_MOVES) do EVENT_MANAGER:RegisterForEvent(ns, event, MarkMailActivity) end
        if ourOpenPending then
            local fn = ourOpenPending
            ourOpenPending = nil
            mailboxOpen = "ours"
            fn()
        else
            mailboxOpen = "other"
        end
    end)
end

local MailPump
local pumpScheduled = false

-- One pending pump at a time, so waiting jobs don't start several polling loops.
local function SchedulePump(ms)
    if pumpScheduled then return end
    pumpScheduled = true
    zo_callLater(function() pumpScheduled = false; MailPump() end, ms)
end

-- 2026.12.23.04 (full review A2): SendMail(to, subject, body) goes out through the game's one
-- "mail being written" slot, so gold, a C.O.D. amount or items you left in a mail you started
-- would travel with our mail, and your started mail would be emptied. True while you have a
-- mail started: our mails wait until you send or clear it. The addon never clears it for you.
local function OwnDraft()
    if GetQueuedMoneyAttachment() > 0 or GetQueuedCOD() > 0 then return true end
    for slot = 1, MAIL_MAX_ATTACHED_ITEMS do
        local _, _, _, stack = GetQueuedItemAttachmentInfo(slot)
        if stack and stack > 0 then return true end
    end
    local send = MAIL_SEND
    if send and send.to and send.subject and send.body then
        return send.to:GetText() ~= "" or send.subject:GetText() ~= "" or send.body:GetText() ~= ""
    end
    return false
end

local draftTold = false   -- the "waiting for your started mail" line is said once per wait

local function Blocked()
    -- Opening the mailbox would pull you out of a guild bank, crafting station or dialogue,
    -- so wait until you're free.
    if IsUnitInCombat("player") or IsUnitDead("player") or IsInteracting()
        or SCENE_MANAGER:IsShowing("mailInbox") or SCENE_MANAGER:IsShowing("mailSend") then
        return true
    end
    if OwnDraft() then
        if not draftTold then
            draftTold = true
            U.Print(GetString(SI_FURYSGUILDTOOLSET_MAIL_WAITS_FOR_YOUR_DRAFT), #mailQueue)
        end
        return true
    end
    draftTold = false
    return false
end

local function RunJob(job)
    local token = {}
    job.token = token
    job.tries = (job.tries or 0) + 1
    local opened = false
    local function Finish(ok, reason)
        if job.token ~= token then return end
        job.token = nil
        ourOpenPending = nil
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_Mail", EVENT_MAIL_SEND_SUCCESS)
        EVENT_MANAGER:UnregisterForEvent("FurysGuildToolset_Mail", EVENT_MAIL_SEND_FAILED)
        -- Close the mailbox we opened, but only once other addons are done with it.
        WhenMailQuiet(function()
            if mailboxOpen == "ours" or (opened and mailboxOpen == nil) then CloseMailbox() end
            if mailboxOpen == "ours" then mailboxOpen = nil end
            table.remove(mailQueue, 1)
            if not ok and job.tries < MAIL_TRIES and not job.final then
                local wait = MAIL_RETRY_MS[job.tries] or MAIL_RETRY_MS[#MAIL_RETRY_MS]
                U.Print(GetString(SI_FURYSGUILDTOOLSET_MAIL_TO_DIDN_T_GO_THROUGH),
                    job.to, reason or "unknown", wait / 1000, job.tries + 1, MAIL_TRIES)
                job.notBefore = Now() + wait
                mailQueue[#mailQueue + 1] = job
                mailBusy = false
                SchedulePump(1500)
                return
            end
            mailBusy = false
            if job.onResult then job.onResult(ok, reason) end
            SchedulePump(1500)
        end, 20000)
    end
    local function Send()
        if job.token ~= token then return end
        if not mailboxOpen then
            Finish(false, "another addon closed the mailbox")
            return
        end
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Mail", EVENT_MAIL_SEND_SUCCESS, function() Finish(true) end)
        EVENT_MANAGER:RegisterForEvent("FurysGuildToolset_Mail", EVENT_MAIL_SEND_FAILED, function(_, reason)
            if MAIL_FINAL[reason] then job.final = true end
            Finish(false, GetString("SI_SENDMAILRESULT", reason) ~= "" and GetString("SI_SENDMAILRESULT", reason) or tostring(reason))
        end)
        -- 1.34.47: no answer from the server doesn't mean the mail wasn't sent. Sending it again
        -- could put two copies in their mailbox, so a mail that timed out is not tried again.
        zo_callLater(function()
            if job.token ~= token then return end
            job.final = true
            Finish(false, "the server didn't answer in time; the mail may still have arrived, so it was not sent again")
        end, MAIL_TIMEOUT_MS)
        -- 2026.12.23.04: you started a mail of your own while the mailbox opened; try later.
        if OwnDraft() then
            Finish(false, GetString(SI_FURYSGUILDTOOLSET_MAIL_YOU_STARTED_ONE))
            return
        end
        SendMail(job.to, job.subject, job.body)
    end
    if mailboxOpen then
        -- Still open after the longest wait (another addon left it open): send through it.
        Send()
        return
    end
    ourOpenPending = function()
        opened = true
        -- Other addons start on the mailbox the moment it opens; let them finish first.
        zo_callLater(function() WhenMailQuiet(Send, 20000) end, 1500)
    end
    zo_callLater(function()
        if job.token == token and not opened then Finish(false, "the mailbox didn't open") end
    end, MAIL_TIMEOUT_MS + 25000)
    RequestOpenMailbox()
end

MailPump = function()
    if mailBusy or #mailQueue == 0 then return end
    if Blocked() then
        SchedulePump(5000)
        return
    end
    local job = mailQueue[1]
    -- 1.34.44: a job stopped before it started (Raffle confirmations: Stop sending) is dropped.
    if job.cancelled then
        table.remove(mailQueue, 1)
        if job.onResult then job.onResult(false, "stopped") end
        SchedulePump(100)
        return
    end
    -- 1.34.45: a job with build() gets its subject and text made right before it goes out, so
    -- it says what is true then (Raffle confirmations: tickets bought while it waited). build()
    -- returning nothing means the mail isn't needed any more.
    -- 1.34.46: the game never sends mail to your own account; don't open the mailbox for it.
    if zo_strlower(job.to or "") == zo_strlower(GetDisplayName()) then
        table.remove(mailQueue, 1)
        if job.onResult then job.onResult(false, "self") end
        SchedulePump(100)
        return
    end
    if job.build and not job.token then
        local subject, body = job.build()
        if not subject then
            table.remove(mailQueue, 1)
            if job.onResult then job.onResult(false, "skipped") end
            SchedulePump(100)
            return
        end
        job.subject, job.body = subject, body
    end
    if job.notBefore and Now() < job.notBefore then
        SchedulePump(job.notBefore - Now() + 100)
        return
    end
    -- Wait while another addon (or you) has the mailbox open or mail is still moving.
    job.waitStart = job.waitStart or Now()
    local waited = Now() - job.waitStart
    if waited < MAIL_MAX_WAIT_MS and (mailboxOpen or not MailQuiet()) then
        SchedulePump(MAIL_POLL_MS * 2)
        return
    end
    job.waitStart = nil
    mailBusy = true
    RunJob(job)
end

-- How many mails are waiting or going out in the background (1.34.45).
function Actions.MailsWaiting()
    return #mailQueue
end

-- Returns the job; set job.cancelled = true to drop it if it hasn't started yet (1.34.44).
function Actions.SendMailNow(to, subject, body, onResult, build)
    local job = { to = to, subject = subject, body = body, onResult = onResult, build = build }
    mailQueue[#mailQueue + 1] = job
    MailPump()
    return job
end

-- Demotes without a dialog. Used only by the opt-in "Auto-demote" bank setting.
-- Refuses anyone at or above your own rank.
-- Returns true, newRankName, newRankIndex, oldRankName on success, or false, reason.
function Actions.DemoteNow(guildId, displayName, targetRankIndex)
    if not U.IsMember(guildId, displayName) then return false, "no longer in the guild" end
    if not U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE) then return false, "your rank can't demote" end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if not currentRank or currentRank <= myRank then return false, "at or above your rank" end
    local numRanks = GetNumGuildRanks(guildId)
    if targetRankIndex and targetRankIndex > 0 and targetRankIndex <= numRanks then
        if currentRank >= targetRankIndex then return false, "already at or below that rank" end
        GuildSetRank(guildId, displayName, targetRankIndex)
        return true, GetFinalGuildRankName(guildId, targetRankIndex), targetRankIndex, GetFinalGuildRankName(guildId, currentRank)
    end
    if currentRank >= numRanks then return false, "already the lowest rank" end
    GuildDemote(guildId, displayName)
    return true, GetFinalGuildRankName(guildId, currentRank + 1), currentRank + 1, GetFinalGuildRankName(guildId, currentRank)
end

-- The ranks you may give someone, as menu entries { label, callback, disabled }; picking one
-- asks for confirmation. Only ranks below your own are offered (the game won't let you set
-- others). 1.34.76: a list for a LibCustomMenu submenu; when nothing can be set, one greyed-out
-- line says why.
function Actions.RankEntries(guildId, displayName, onDone, demoteNote)
    if not U.IsMember(guildId, displayName) then
        return { { label = string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_NOT_IN_GUILD_ANY_MORE), displayName, U.GuildName(guildId)), disabled = true } }
    end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local myRank = U.GetMemberRank(guildId, GetDisplayName()) or 1
    if currentRank and currentRank <= myRank then
        return { { label = string.format(GetString(SI_FURYSGUILDTOOLSET_NAME_IS_AT_OR_ABOVE_YOUR_RANK), displayName), disabled = true } }
    end
    -- 1.34.52: only the ranks you may set are listed: higher ones need the right to promote,
    -- lower ones the right to demote. Their current rank stays in the list, as a marker.
    local canPromote = U.HasPermission(guildId, GUILD_PERMISSION_PROMOTE)
    local canDemote = U.HasPermission(guildId, GUILD_PERMISSION_DEMOTE)
    local entries = {}
    for rankIndex = myRank + 1, GetNumGuildRanks(guildId) do
        local allowed = rankIndex == currentRank or (currentRank ~= nil and rankIndex < currentRank and canPromote)
            or (currentRank ~= nil and rankIndex > currentRank and canDemote)
        if allowed then
            local rankName = GetFinalGuildRankName(guildId, rankIndex)
            local label = rankName
            if rankIndex == currentRank then label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_CURRENT), label) end
            if not DoesGuildRankHavePermission(guildId, rankIndex, GUILD_PERMISSION_BANK_WITHDRAW) then
                label = string.format(GetString(SI_FURYSGUILDTOOLSET_RANK_NO_BANK), label)
            end
            local index = rankIndex
            entries[#entries + 1] = { label = label, disabled = index == currentRank, callback = function()
                if index == currentRank then return end
                Actions.SetRank(guildId, displayName, index, onDone, demoteNote)
            end }
        end
    end
    if #entries == 0 then
        entries[1] = { label = GetString(SI_FURYSGUILDTOOLSET_YOUR_RANK_MAY_NOT_PROMOTE_OR), disabled = true }
    end
    return entries
end

-- The same list as a menu under the clicked button.
function Actions.ChooseRank(owner, guildId, displayName, onDone, demoteNote)
    ClearMenu()
    for _, entry in ipairs(Actions.RankEntries(guildId, displayName, onDone, demoteNote)) do
        AddCustomMenuItem(entry.label, entry.callback, nil, nil, nil, nil, nil, nil, nil, nil, nil, not entry.disabled)
    end
    ShowMenu(owner)
end

-- demoteNote: extra confirm line shown only when this lowers the rank.
-- onDone(rankName, lowered)
function Actions.SetRank(guildId, displayName, rankIndex, onDone, demoteNote)
    if not NeedMember(guildId, displayName) then return end
    local currentRank = U.GetMemberRank(guildId, displayName)
    local promoting = currentRank and rankIndex < currentRank
    if promoting then
        if not Need(guildId, GUILD_PERMISSION_PROMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_PROMOTE_MEMBERS) then return end
    elseif not Need(guildId, GUILD_PERMISSION_DEMOTE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_DEMOTE_MEMBERS) then
        return
    end
    local rankName = GetFinalGuildRankName(guildId, rankIndex)
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_SET_GUILD_RANK),
        zo_strformat(GetString(SI_FURYSGUILDTOOLSET_SET_S_RANK_IN_FROM_TO), displayName, U.GuildName(guildId),
            currentRank and GetFinalGuildRankName(guildId, currentRank) or "?", rankName)
            .. ((demoteNote and not promoting) and ("\n\n" .. demoteNote) or ""),
        function()
            GuildSetRank(guildId, displayName, rankIndex)
            U.Print(GetString(SI_FURYSGUILDTOOLSET_SET_TO_IN), displayName, rankName, U.GuildName(guildId))
            if onDone then onDone(rankName, not promoting) end
        end)
end

function Actions.Blacklist(guildId, displayName, note, silent)
    if not Need(guildId, GUILD_PERMISSION_MANAGE_BLACKLIST, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE_THE_BLACKLIST) then return false end
    note = (note or ""):sub(1, BLACKLIST_NOTE_MAX)
    local result = AddToGuildBlacklistByDisplayName(guildId, displayName, note)
    if result == GUILD_BLACKLIST_RESPONSE_BLACKLIST_SUCCESSFULLY_ADDED then
        if not silent then U.Print(GetString(SI_FURYSGUILDTOOLSET_BLACKLISTED_IN), displayName, U.GuildName(guildId)) end
        GT:GetModule("blacklistby"):NoteOwn(guildId, displayName)   -- 2026.12.13.12: Bad Guys "Blacklisted by"
        -- 2026.12.11.02: blacklisting moves someone up from Watch, so their watch entry goes.
        local hoppers = GT:GetModule("hoppers")
        if hoppers.sv and hoppers:GetWatch(displayName) then
            hoppers:RemoveWatch(displayName)
            -- The game's blacklist fills in after the server answers: redraw again so they show as Blacklisted.
            zo_callLater(function() GT.Report:RefreshIfShown() end, 2000)
        end
        return true
    elseif result == GUILD_BLACKLIST_RESPONSE_ALREADY_BLACKLISTED then
        if not silent then U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_ALREADY_ON_THE_BLACKLIST), displayName, U.GuildName(guildId)) end
        return true
    end
    U.Print(GetString(SI_FURYSGUILDTOOLSET_COULDN_T_BLACKLIST_IN), displayName, U.GuildName(guildId),
        GetString("SI_GUILDBLACKLISTRESPONSE", result))
    return false
end

-- Adds a line to the end of a member's guild note (their existing note is kept).
-- Asks first and shows the line. Refuses when the note would go over the game's limit.
local GUILD_NOTE_MAX = 254

-- Adds one line to a member's guild note right away, with no dialog (used after an
-- auto-demote). Returns true, or false and the reason. A line already in the note is not
-- added twice, and a note that would go over the game's limit is left as it is.
function Actions.AppendNoteNow(guildId, displayName, line)
    if not U.HasPermission(guildId, GUILD_PERMISSION_NOTE_EDIT) then return false, "your rank can't edit member notes" end
    local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    if not index then return false, "no longer in the guild" end
    local _, current = GetGuildMemberInfo(guildId, index)
    current = current or ""
    if current:find(line, 1, true) then return false, "the note already has this line" end
    local note = (current == "") and line or (current .. "\n" .. line)
    if #note > GUILD_NOTE_MAX then
        return false, string.format("their note has %d characters and the line needs %d more (limit %d)", #current, #note - #current, GUILD_NOTE_MAX)
    end
    SetGuildMemberNote(guildId, index, note)
    return true
end

function Actions.AppendNote(guildId, displayName, line, onDone)
    if not NeedMember(guildId, displayName) then return end
    if not Need(guildId, GUILD_PERMISSION_NOTE_EDIT, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_EDIT_MEMBER_NOTES) then return end
    local memberIndex = GetGuildMemberIndexFromDisplayName(guildId, displayName)
    local _, oldNote = GetGuildMemberInfo(guildId, memberIndex)
    oldNote = oldNote or ""
    if oldNote:find(line, 1, true) then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_IN_ALREADY_HAS_THIS), displayName, U.GuildName(guildId))
        return
    end
    local newNote = (oldNote == "") and line or (oldNote .. "\n" .. line)
    if #newNote > GUILD_NOTE_MAX then
        U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_IN_HAS_CHARACTERS_AND),
            displayName, U.GuildName(guildId), #oldNote, #newNote - #oldNote, GUILD_NOTE_MAX)
        return
    end
    Actions.Confirm(GetString(SI_FURYSGUILDTOOLSET_ADD_TO_GUILD_NOTE), zo_strformat(GetString(SI_FURYSGUILDTOOLSET_ADD_THIS_LINE_TO_S_NOTE), displayName, U.GuildName(guildId))
        .. "\n\n" .. line .. GetString(SI_FURYSGUILDTOOLSET_THEIR_CURRENT_NOTE_IS_KEPT), function()
        -- Look the member up again: the roster can change while the dialog is open.
        local index = GetGuildMemberIndexFromDisplayName(guildId, displayName)
        if not index then U.Print(GetString(SI_FURYSGUILDTOOLSET_IS_NO_LONGER_IN), displayName, U.GuildName(guildId)) return end
        local _, current = GetGuildMemberInfo(guildId, index)
        current = current or ""
        local note = (current == "") and line or (current .. "\n" .. line)
        if #note > GUILD_NOTE_MAX then
            U.Print(GetString(SI_FURYSGUILDTOOLSET_S_NOTE_CHANGED_AND_THE_LINE), displayName)
            return
        end
        SetGuildMemberNote(guildId, index, note)
        U.Print(GetString(SI_FURYSGUILDTOOLSET_ADDED_TO_S_NOTE_IN), displayName, U.GuildName(guildId), line)
        if onDone then onDone() end
    end)
end

-- Kick / blacklist window ---------------------------------------------------------
-- Kick, Kick and blacklist and Blacklist all go through one confirm window. When
-- blacklisting it has a reason box (prefilled, you can change it) that becomes the
-- blacklist note and the reason in the mail. A kick from the Inactive tab can mail the
-- member why and that they're welcome back; a blacklist can mail them the reason. Both
-- mails are off until you turn them on in the guild's settings, and the Mail button in the
-- window turns the mail on or off for that one person. The mail is sent after you click
-- Confirm, in the background (normal postage).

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
    return subject, body:sub(1, MAIL_BODY_MAX)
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
    FurysGuildToolset_RemoveDialogMail:SetText(removeJob.sendMail and (GetString(SI_FURYSGUILDTOOLSET_SEND_MAIL_YES)) or GetString(SI_FURYSGUILDTOOLSET_SEND_MAIL_NO))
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
        if removeJob.kick then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_REMOVES_THEM_FROM_THE_GUILD) end
        if removeJob.blacklist then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_ADDS_THEM_TO_THE_GUILD_BLACKLIST) end
        if removeJob.canMail and removeJob.sendMail then parts[#parts + 1] = GetString(SI_FURYSGUILDTOOLSET_SENDS_THEM_THE_MAIL_HOVER_SEND) end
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
        height = height + 12 + FurysGuildToolset_RemoveDialogReasonLabel:GetTextHeight() + 4 + FurysGuildToolset_RemoveDialogReason:GetHeight()
    end
    c:SetHeight(height + 18 + 30 + 22)
end

-- job = { guildId, name, kick = bool, blacklist = bool, reason = prefill text,
--         inactive = { days, limitDays } for a kick from the Inactive tab, onDone = fn }
function Actions.ConfirmRemove(job)
    if job.kick then
        if not NeedMember(job.guildId, job.name) then return end
        if not Need(job.guildId, GUILD_PERMISSION_REMOVE, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_REMOVE_MEMBERS) then return end
    end
    if job.blacklist and not Need(job.guildId, GUILD_PERMISSION_MANAGE_BLACKLIST, SI_FURYSGUILDTOOLSET_YOUR_RANK_IN_CAN_T_MANAGE_THE_BLACKLIST) then return end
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
