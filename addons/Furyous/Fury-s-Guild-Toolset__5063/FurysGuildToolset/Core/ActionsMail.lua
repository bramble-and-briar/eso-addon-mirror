-- Officer actions: mail sent in the background for the opt-in auto-demote and the welcome mails. See Actions.lua.

local GT = FurysGuildToolset
local U = GT.Util
local Actions = GT.Actions

-- Background mail for the opt-in auto-demote and automatic welcome mails. The game only sends mail
-- while the mailbox is open, so we open it quietly, send, and close it. Waits while you're in combat
-- or using the mail window yourself.
local mailQueue, mailBusy = {}, false
local MAIL_TIMEOUT_MS = 15000
local MAIL_TRIES = 3
local MAIL_RETRY_MS = { 30000, 60000 }   -- wait before the 2nd and the 3rd try
local MAIL_QUIET_MS = 5000               -- no mail moved for this long = other addons are done
local MAIL_MAX_WAIT_MS = 120000          -- never wait longer than this for others
local MAIL_POLL_MS = 1000

-- Failures that another try can't fix. These end the job at once.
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

-- The other mail events are only watched while a mailbox is open.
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

-- SendMail(to, subject, body) goes out through the game's one "mail being written" slot, so gold, a
-- C.O.D. amount or items you left in a mail you started would travel with our mail, and your started
-- mail would be emptied.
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
        -- No answer from the server doesn't mean the mail wasn't sent. Sending it again could put two
        -- copies in their mailbox, so a mail that timed out is not tried again.
        zo_callLater(function()
            if job.token ~= token then return end
            job.final = true
            Finish(false, "the server didn't answer in time; the mail may still have arrived, so it was not sent again")
        end, MAIL_TIMEOUT_MS)
        -- You started a mail of your own while the mailbox opened; try later.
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
    -- A job stopped before it started (Raffle confirmations: Stop sending) is dropped.
    if job.cancelled then
        table.remove(mailQueue, 1)
        if job.onResult then job.onResult(false, "stopped") end
        SchedulePump(100)
        return
    end
    -- A job with build() gets its subject and text made right before it goes out, so it says what is
    -- true then (Raffle confirmations: tickets bought while it waited). build() returning nothing
    -- means the mail isn't needed any more.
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

-- How many mails are waiting or going out in the background.
function Actions.MailsWaiting()
    return #mailQueue
end

-- Returns the job; set job.cancelled = true to drop it if it hasn't started yet.
function Actions.SendMailNow(to, subject, body, onResult, build)
    local job = { to = to, subject = subject, body = body, onResult = onResult, build = build }
    mailQueue[#mailQueue + 1] = job
    MailPump()
    return job
end
