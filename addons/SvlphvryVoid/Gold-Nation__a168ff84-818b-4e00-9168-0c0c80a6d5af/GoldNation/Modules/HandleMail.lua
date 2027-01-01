GoldNation.HandleMail = {}

local EVENT_NAMESPACE = "GoldNationHandleMail"
local MAIL_ACTION_TIMEOUT_MS = 15000
local GOLD_PER_TICKET = 1000
local pendingAction
local scanQueued = false
local initialized = false
local blockedMailIds = {}
local ScheduleScan

local function DeliverMailError(message)
    GoldNation.DeliverMessage("Mail automation: " .. message, "error")
end

local function GetMailAttachments(mailId)
    local itemCount, money, cod = GetMailAttachmentInfo(mailId)
    return tonumber(itemCount) or 0, tonumber(money) or 0, tonumber(cod) or 0
end

local function MailExists(mailId)
    local currentMailId = GetNextMailId(nil)
    while currentMailId do
        if currentMailId == mailId then
            return true
        end
        currentMailId = GetNextMailId(currentMailId)
    end
    return false
end

ScheduleScan = function()
    if scanQueued or pendingAction then
        return
    end

    scanQueued = true
    zo_callLater(function()
        scanQueued = false
        if pendingAction then
            return
        end

        local openSystemMail = savedVariables.GN_OpenSystemMail
        local collectRaffleFunds = savedVariables.GN_CollectRaffleFunds
        local hasRafflePermissions = collectRaffleFunds
            and GoldNation.Raffle
            and GoldNation.Raffle.HasRequiredPermissions()
        if not openSystemMail and not hasRafflePermissions then
            return
        end

        local guildId
        if hasRafflePermissions then
            guildId = GoldNation.Guild.GetSelectedGuildId()
        end

        local currentMailId = GetNextMailId(nil)
        while currentMailId do
            local senderDisplayName, _, _, _, unread, fromSystem,
                fromCustomerService, returned, itemCount, money, cod =
                GetMailItemInfo(currentMailId)
            itemCount = tonumber(itemCount) or 0
            money = tonumber(money) or 0
            cod = tonumber(cod) or 0

            if not blockedMailIds[currentMailId] and not returned and cod == 0 then
                if (fromSystem or fromCustomerService) and (itemCount > 0 or money > 0)
                    and openSystemMail then
                    pendingAction = {
                        kind = "system",
                        mailId = currentMailId,
                        unread = unread,
                        stage = "reading",
                    }
                    RequestReadMail(currentMailId)
                    if unread == false then
                        zo_callLater(function()
                            if pendingAction and pendingAction.mailId == currentMailId
                                and pendingAction.stage == "reading" then
                                GoldNation.HandleMail.OnMailReadable(currentMailId)
                            end
                        end, 0)
                    else
                        GoldNation.HandleMail.ScheduleTimeout("reading")
                    end
                    return
                end

                if not fromSystem and not fromCustomerService
                    and hasRafflePermissions
                    and money > 0 and money % GOLD_PER_TICKET == 0 then
                    local memberIndex = GoldNation.HandleMail.FindGuildMember(guildId, senderDisplayName)
                    if memberIndex then
                        pendingAction = {
                            kind = "raffle",
                            mailId = currentMailId,
                            unread = unread,
                            amount = money,
                            tickets = money / GOLD_PER_TICKET,
                            guildId = guildId,
                            memberIndex = memberIndex,
                            stage = "reading",
                        }
                        RequestReadMail(currentMailId)
                        if unread == false then
                            zo_callLater(function()
                                if pendingAction and pendingAction.mailId == currentMailId
                                    and pendingAction.stage == "reading" then
                                    GoldNation.HandleMail.OnMailReadable(currentMailId)
                                end
                            end, 0)
                        else
                            GoldNation.HandleMail.ScheduleTimeout("reading")
                        end
                        return
                    end
                end
            end

            currentMailId = GetNextMailId(currentMailId)
        end
    end, 0)
end

local function ClearPendingAction()
    pendingAction = nil
    ScheduleScan()
end

local function BlockAndClearPendingAction()
    if pendingAction then
        blockedMailIds[pendingAction.mailId] = true
    end
    pendingAction = nil
    ScheduleScan()
end

local function ScheduleTimeout(expectedStage)
    local action = pendingAction
    if not action then
        return
    end

    zo_callLater(function()
        if pendingAction ~= action or action.stage ~= expectedStage then
            return
        end

        local itemCount, money = GetMailAttachments(action.mailId)
        if action.kind == "system" then
            if action.stage == "system_items" and itemCount == 0 then
                GoldNation.HandleMail.ContinueSystemMail(action)
            elseif action.stage == "system_money" and money == 0 then
                GoldNation.HandleMail.DeleteCollectedSystemMail(action)
            elseif action.stage == "system_delete" and not MailExists(action.mailId) then
                ClearPendingAction()
            else
                DeliverMailError("Could not finish collecting system mail; the message was left in your inbox.")
                BlockAndClearPendingAction()
            end
        elseif action.kind == "raffle" and action.stage == "raffle_note" then
            if GoldNation.HandleMail.IsGuildNoteUpdated(action) then
                GoldNation.HandleMail.CollectRafflePayment(action)
            else
                DeliverMailError("Could not confirm the guild member note update; the payment was not collected.")
                BlockAndClearPendingAction()
            end
        elseif action.kind == "raffle" and action.stage == "raffle_money" then
            if money == 0 then
                ClearPendingAction()
            else
                GoldNation.HandleMail.RollbackRaffleNote(action)
                DeliverMailError("Could not collect the raffle payment; the member note was restored when possible.")
                BlockAndClearPendingAction()
            end
        elseif action.stage == "reading" then
            DeliverMailError("Could not open a message; it was left in your inbox.")
            BlockAndClearPendingAction()
        end
    end, MAIL_ACTION_TIMEOUT_MS)
end

local function EventMatchesPendingMail(mailId)
    return not mailId or (pendingAction and pendingAction.mailId == mailId)
end

function GoldNation.HandleMail.ScheduleTimeout(expectedStage)
    ScheduleTimeout(expectedStage)
end

function GoldNation.HandleMail.FindGuildMember(guildId, senderDisplayName)
    if not guildId or type(senderDisplayName) ~= "string"
        or type(GetNumGuildMembers) ~= "function"
        or type(GetGuildMemberInfo) ~= "function" then
        return
    end

    local senderName = string.lower(senderDisplayName)
    for memberIndex = 1, GetNumGuildMembers(guildId) do
        local memberName = GetGuildMemberInfo(guildId, memberIndex)
        if type(memberName) == "string" and string.lower(memberName) == senderName then
            return memberIndex
        end
    end
end

local function UpdateTicketCount(note, addedTickets)
    note = type(note) == "string" and note or ""
    local startIndex, endIndex, existingTickets = string.find(
        note,
        "(%d+)%s+[Tt][Ii][Cc][Kk][Ee][Tt][Ss]"
    )
    local updatedTickets = (tonumber(existingTickets) or 0) + addedTickets
    local ticketText = tostring(updatedTickets) .. " Tickets"

    if startIndex then
        return string.sub(note, 1, startIndex - 1)
            .. ticketText
            .. string.sub(note, endIndex + 1)
    end

    if note ~= "" then
        note = note .. " "
    end
    return note .. ticketText
end

function GoldNation.HandleMail.IsGuildNoteUpdated(action)
    if type(GetGuildMemberInfo) ~= "function" then
        return false
    end

    local _, note = GetGuildMemberInfo(action.guildId, action.memberIndex)
    return note == action.updatedNote
end

function GoldNation.HandleMail.CollectRafflePayment(action)
    if pendingAction ~= action or action.stage == "raffle_money" then
        return
    end
    if not savedVariables.GN_CollectRaffleFunds then
        GoldNation.HandleMail.RollbackRaffleNote(action)
        ClearPendingAction()
        return
    end
    if GoldNation.Guild.GetSelectedGuildId() ~= action.guildId
        or not GoldNation.Raffle.HasRequiredPermissions() then
        DeliverMailError("Raffle permissions or selected guild changed; the payment was not collected.")
        GoldNation.HandleMail.RollbackRaffleNote(action)
        BlockAndClearPendingAction()
        return
    end

    local itemCount, money, cod = GetMailAttachments(action.mailId)
    if cod ~= 0 or money ~= action.amount then
        DeliverMailError("The raffle payment changed before collection; it was not collected.")
        GoldNation.HandleMail.RollbackRaffleNote(action)
        BlockAndClearPendingAction()
        return
    end

    action.stage = "raffle_money"
    TakeMailAttachedMoney(action.mailId)
    ScheduleTimeout("raffle_money")
end

function GoldNation.HandleMail.RollbackRaffleNote(action)
    if not GoldNation.HandleMail.IsGuildNoteUpdated(action)
        or type(SetGuildMemberNote) ~= "function" then
        return
    end

    SetGuildMemberNote(action.guildId, action.memberIndex, action.originalNote)
end

function GoldNation.HandleMail.DeleteCollectedSystemMail(action)
    if pendingAction ~= action then
        return
    end

    local itemCount, money = GetMailAttachments(action.mailId)
    if itemCount > 0 or money > 0 then
        DeliverMailError("System mail still has attachments; it was not deleted.")
        BlockAndClearPendingAction()
        return
    end
    if not MailExists(action.mailId) then
        ClearPendingAction()
        return
    end

    action.stage = "system_delete"
    DeleteMail(action.mailId, false)
    ScheduleTimeout("system_delete")
end

function GoldNation.HandleMail.ContinueSystemMail(action)
    if pendingAction ~= action then
        return
    end

    local itemCount, money, cod = GetMailAttachments(action.mailId)
    if cod ~= 0 then
        DeliverMailError("System mail has a COD charge; it was left untouched.")
        BlockAndClearPendingAction()
        return
    end
    if itemCount > 0 then
        action.stage = "system_items"
        TakeMailAttachedItems(action.mailId)
        ScheduleTimeout("system_items")
    elseif money > 0 then
        action.stage = "system_money"
        TakeMailAttachedMoney(action.mailId)
        ScheduleTimeout("system_money")
    else
        GoldNation.HandleMail.DeleteCollectedSystemMail(action)
    end
end

function GoldNation.HandleMail.OnMailReadable(mailId)
    local action = pendingAction
    if not action or action.mailId ~= mailId or action.stage ~= "reading" then
        return
    end

    if action.kind == "system" then
        if not savedVariables.GN_OpenSystemMail then
            ClearPendingAction()
            return
        end
        GoldNation.HandleMail.ContinueSystemMail(action)
        return
    end

    if not savedVariables.GN_CollectRaffleFunds then
        ClearPendingAction()
        return
    end
    if GoldNation.Guild.GetSelectedGuildId() ~= action.guildId
        or not GoldNation.Raffle.HasRequiredPermissions() then
        DeliverMailError("Raffle permissions or selected guild changed; the payment was not collected.")
        BlockAndClearPendingAction()
        return
    end

    local _, money, cod = GetMailAttachments(action.mailId)
    if cod ~= 0 or money ~= action.amount then
        DeliverMailError("The raffle payment changed before collection; it was not collected.")
        BlockAndClearPendingAction()
        return
    end

    local _, currentNote = GetGuildMemberInfo(action.guildId, action.memberIndex)
    action.originalNote = type(currentNote) == "string" and currentNote or ""
    action.updatedNote = UpdateTicketCount(action.originalNote, action.tickets)
    action.stage = "raffle_note"
    SetGuildMemberNote(action.guildId, action.memberIndex, action.updatedNote)

    if GoldNation.HandleMail.IsGuildNoteUpdated(action) then
        GoldNation.HandleMail.CollectRafflePayment(action)
    else
        ScheduleTimeout("raffle_note")
    end
end

local function OnMailReadable(_, mailId)
    GoldNation.HandleMail.OnMailReadable(mailId)
end

local function OnItemCollectionSuccess(_, mailId)
    local action = pendingAction
    if not action or action.kind ~= "system" or action.stage ~= "system_items"
        or not EventMatchesPendingMail(mailId) then
        return
    end
    local itemCount = GetMailAttachments(action.mailId)
    if itemCount > 0 then
        return
    end
    GoldNation.HandleMail.ContinueSystemMail(action)
end

local function OnMoneyCollectionSuccess(_, mailId)
    local action = pendingAction
    if not action or not EventMatchesPendingMail(mailId) then
        return
    end

    if action.kind == "system" and action.stage == "system_money" then
        local _, money = GetMailAttachments(action.mailId)
        if money == 0 then
            GoldNation.HandleMail.DeleteCollectedSystemMail(action)
        end
    elseif action.kind == "raffle" and action.stage == "raffle_money" then
        local _, money = GetMailAttachments(action.mailId)
        if money == 0 then
            ClearPendingAction()
        end
    end
end

local function OnMailRemoved(_, mailId)
    if pendingAction and pendingAction.kind == "system"
        and pendingAction.stage == "system_delete"
        and mailId == pendingAction.mailId then
        ClearPendingAction()
    end
end

local function OnGuildMemberNoteChanged()
    local action = pendingAction
    if action and action.kind == "raffle" and action.stage == "raffle_note"
        and savedVariables.GN_CollectRaffleFunds
        and GoldNation.HandleMail.IsGuildNoteUpdated(action) then
        GoldNation.HandleMail.CollectRafflePayment(action)
    end
end

local function RegisterEvent(eventName, callback)
    local eventId = rawget(_G, eventName)
    if eventId then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, eventId, callback)
    end
end

local function OnMailboxOpened()
    blockedMailIds = {}
    ScheduleScan()
end

function GoldNation.HandleMail.SetSystemMailEnabled(enabled)
    savedVariables.GN_OpenSystemMail = enabled == true
    if savedVariables.GN_OpenSystemMail then
        ScheduleScan()
    end
end

function GoldNation.HandleMail.SetRaffleCollectionEnabled(enabled)
    if enabled and (not GoldNation.Raffle or not GoldNation.Raffle.HasRequiredPermissions()) then
        return false
    end

    savedVariables.GN_CollectRaffleFunds = enabled == true
    if savedVariables.GN_CollectRaffleFunds then
        ScheduleScan()
    end
    return true
end

function GoldNation.HandleMail.Initialize()
    if initialized then
        return
    end
    initialized = true

    RegisterEvent("EVENT_MAIL_OPEN_MAILBOX", OnMailboxOpened)
    RegisterEvent("EVENT_MAIL_INBOX_UPDATE", ScheduleScan)
    RegisterEvent("EVENT_MAIL_READABLE", OnMailReadable)
    RegisterEvent("EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS", OnItemCollectionSuccess)
    RegisterEvent("EVENT_MAIL_TAKE_ATTACHED_MONEY_SUCCESS", OnMoneyCollectionSuccess)
    RegisterEvent("EVENT_MAIL_REMOVED", OnMailRemoved)
    RegisterEvent("EVENT_GUILD_MEMBER_NOTE_CHANGED", OnGuildMemberNoteChanged)
end
