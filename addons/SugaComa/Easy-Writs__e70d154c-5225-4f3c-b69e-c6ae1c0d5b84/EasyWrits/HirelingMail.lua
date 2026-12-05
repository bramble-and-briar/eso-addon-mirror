local subjects = {
    ["Raw Enchanter Materials"] = true,
    ["Raw Clothier Materials"] = true,
    ["Raw Blacksmith Materials"] = true,
    ["Raw Woodworker Materials"] = true,
    ["Raw Provisioner Materials"] = true,
}

local function IsHirelingMail(id)
    local _, _, subject, _, _, system, support, returned, attachments, money, cod = GetMailItemInfo(id)
    return subjects[subject] and system and not support and not returned
        and attachments and attachments > 0 and money == 0 and cod == 0
end

function EasyWritsInstallHirelingMail(settings)
    local key = "EasyWritsHirelingMail"
    local mailboxOpen, scheduled, pending
    local attempted = {}
    local CollectNext

    local function Schedule()
        if scheduled or not mailboxOpen or not settings.hirelingMail then return end
        local request = {}
        scheduled = request
        zo_callLater(function()
            if scheduled ~= request then return end
            scheduled = nil
            CollectNext()
        end, 500)
    end

    local function Take(request)
        if pending ~= request or request.taking or not mailboxOpen or not settings.hirelingMail then return end
        if not IsHirelingMail(request.id) then
            pending = nil
            Schedule()
            return
        end
        request.taking = true
        ZO_MailInboxShared_TakeAll(request.id)
    end

    CollectNext = function()
        if not mailboxOpen or not settings.hirelingMail or pending then return end
        if GetNumBagFreeSlots(BAG_BACKPACK) == 0 and not IsESOPlusSubscriber() then return end
        local id = GetNextMailId(nil)
        while id do
            local idString = Id64ToString(id)
            if not attempted[idString] and IsHirelingMail(id) then
                attempted[idString] = true
                local request = { id = id, idString = idString }
                pending = request
                if IsReadMailInfoReady(id) then Take(request) else RequestReadMail(id) end
                zo_callLater(function()
                    if pending == request then
                        pending = nil
                        Schedule()
                    end
                end, 5000)
                return
            end
            id = GetNextMailId(id)
        end
    end

    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_OPEN_MAILBOX, function()
        mailboxOpen = true
        attempted = {}
        Schedule()
    end)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_LISTS_INITIALIZED, Schedule)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_INBOX_UPDATE, Schedule)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_CLOSE_MAILBOX, function()
        mailboxOpen, scheduled, pending = nil, nil, nil
    end)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_READABLE, function(_, id)
        if pending and pending.idString == Id64ToString(id) then Take(pending) end
    end)
    EVENT_MANAGER:RegisterForEvent(key, EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS, function(_, id)
        if pending and pending.idString == Id64ToString(id) then
            pending = nil
            Schedule()
        end
    end)
end

