-- Guild Manager mail sending: plain mail, gold, or one item from the backpack.
-- Follows the game's own steps: the console privacy check, open the mailbox, attach, send, close it.

local GM = ESOC_GuildManager
local Mail = {}
GM.Mail = Mail

local TIMEOUT_MS = 15000
local EVENT_NAME = "ESOCGuildManagerMail"
local SEND_RESULT_BUSY = 10   -- "Please wait: processing prior request."

local job
local jobNumber = 0

local function unregisterAll()
    for _, e in ipairs({ EVENT_MAIL_INBOX_UPDATE, EVENT_MAIL_SEND_SUCCESS, EVENT_MAIL_SEND_FAILED, EVENT_MAIL_ATTACHMENT_ADDED }) do
        EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, e)
    end
end

local function finish(ok, reason, busy)
    if not job then return end
    local done = job
    job = nil
    unregisterAll()
    if done.opened then pcall(ClearQueuedMail); pcall(CloseMailbox) end
    pcall(done.callback, ok, reason, busy)
end

local function send()
    if not job then return end
    if job.money and job.money > 0 then
        if not pcall(QueueMoneyAttachment, job.money) then return finish(false, "the game wouldn't attach the gold") end
    end
    if not pcall(SendMail, job.to, job.subject, job.body) then finish(false, "the game wouldn't send it") end
end

local function deliver()
    if not job or job.started then return end
    job.started = true
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_MAIL_INBOX_UPDATE)
    pcall(ClearQueuedMail)
    if job.item then
        local attached = false
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_ATTACHMENT_ADDED, function()
            if attached then return end
            attached = true
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_MAIL_ATTACHMENT_ADDED)
            send()
        end)
        if not pcall(QueueItemAttachment, job.item.bag, job.item.slot, 1) then
            return finish(false, "the game wouldn't attach the item")
        end
        zo_callLater(function()
            if job and not attached then
                attached = true
                EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_MAIL_ATTACHMENT_ADDED)
                send()
            end
        end, 1500)
    else
        send()
    end
end

local function openAndSend()
    if not job then return end
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_INBOX_UPDATE, deliver)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_SEND_SUCCESS, function() finish(true) end)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_SEND_FAILED, function(_, reason)
        local text = GM.Safe(GetString, "SI_SENDMAILRESULT", reason)
        finish(false, (text and text ~= "") and text or ("error " .. tostring(reason)), reason == SEND_RESULT_BUSY)
    end)
    job.opened = true
    if not pcall(RequestOpenMailbox) then finish(false, "the mailbox wouldn't open") end
end

-- Sends one mail. options: { money = gold, item = { bag, slot } }.
-- Returns false if another mail is still being sent. callback(ok, reason, busy); busy means try again shortly.
function Mail.Send(to, subject, body, callback, options)
    if job then return false end
    options = options or {}
    jobNumber = jobNumber + 1
    local thisJob = jobNumber
    job = { to = to, subject = subject, body = body, callback = callback, money = options.money, item = options.item }
    zo_callLater(function()
        if job and jobNumber == thisJob then finish(false, "no answer from the game") end
    end, TIMEOUT_MS)

    if ZO_IsConsoleOrGameCoreUI and ZO_IsConsoleOrGameCoreUI() and ZO_ConsoleAttemptCommunicateOrError then
        local ok = pcall(ZO_ConsoleAttemptCommunicateOrError, function(allowed)
            if allowed then openAndSend() else finish(false, "the console won't let you message them") end
        end, to, ZO_PLAYER_CONSOLE_INFO_REQUEST_BLOCK, ZO_CONSOLE_CAN_COMMUNICATE_ERROR_DIALOG, ZO_ID_REQUEST_TYPE_DISPLAY_NAME, to)
        if not ok then finish(false, "the console privacy check failed") end
    else
        openAndSend()
    end
    return true
end

function Mail.Busy()
    return job ~= nil
end

-- Finds an item in the backpack whose name contains the text. Returns { bag, slot, name } or nil.
function Mail.FindItem(text)
    local wanted = string.lower(tostring(text or ""))
    if wanted == "" then return nil end
    for slot = 0, (GM.Safe(GetBagSize, BAG_BACKPACK) or 0) - 1 do
        local name = GM.Safe(GetItemName, BAG_BACKPACK, slot)
        if name and name ~= "" then
            local plain = string.lower(GM.Safe(zo_strformat, "<<1>>", name) or name)
            if string.find(plain, wanted, 1, true) and not GM.Safe(IsItemBound, BAG_BACKPACK, slot) then
                return { bag = BAG_BACKPACK, slot = slot, name = GM.Safe(zo_strformat, "<<1>>", name) or name }
            end
        end
    end
    return nil
end
