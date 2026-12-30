-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0009-transporte-correo-multiparte-rpqp.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.MailTransport = {}
local MailTransport = Addon.MailTransport

local LISTENER_SEND_SUCCESS = "RPQuest_Mail_SendSuccess"
local LISTENER_SEND_FAILED = "RPQuest_Mail_SendFailed"
local LISTENER_OPEN_MAILBOX = "RPQuest_Mail_OpenMailbox"
local LISTENER_CLOSE_MAILBOX = "RPQuest_Mail_CloseMailbox"
local LISTENER_INBOX_UPDATE = "RPQuest_Mail_InboxUpdate"
local LISTENER_MAIL_READABLE = "RPQuest_Mail_Readable"
local LISTENER_MAIL_REMOVED = "RPQuest_Mail_Removed"

local DEFAULT_MAX_BODY_CHARS = 700
local MAX_MAIL_PARTS = 6
local PART_HEADER_RESERVE = 16
local QUEST_SUBJECT_PREFIX = "[RPQuest] "
local COOP_SUBJECT_PREFIX = "[RPQuest:Coop] "
local COMPLETION_SUBJECT_PREFIX = "[RPQuest:Done] "
local REJECTION_SUBJECT_PREFIX = "[RPQuest:Rejected] "
local ACCEPTANCE_SUBJECT_PREFIX = "[RPQuest:Accepted] "
local FAILURE_SUBJECT_PREFIX = "[RPQuest:Failed] "
local PROFILE_SUBJECT_PREFIX = "[RPQuest:Profile] "
local MAILBOX_OPEN_TIMEOUT_MS = 10000
local MAIL_SEND_TIMEOUT_MS = 15000

function MailTransport:Initialize()
    self._listeners = self._listeners or {}
    self._sendQueue = {}
    self._isSending = false
    self._isMailboxOpen = false
    self._waitingForMailboxOpen = false
    self._currentSendItem = nil
    self._sendGen = self._sendGen or 0
    self._sendTotal = 0
    self._sendDone = 0
    self._sendSuccessCount = 0
    self._sendFailCount = 0
    self._openedMailbox = false
    self._failedReportKeys = {}
    self._autoRetriedReportKeys = {}
    if Addon.MailInbox and Addon.MailInbox.Initialize then
        Addon.MailInbox:Initialize()
    end
    self._receivedMails = Addon.MailInbox and Addon.MailInbox._receivedMails or {}
    self._receivedById = Addon.MailInbox and Addon.MailInbox._receivedById or {}
    self._partGroups = Addon.MailInbox and Addon.MailInbox._partGroups or {}
    self._dismissedMailIds = Addon.MailInbox and Addon.MailInbox._dismissedMailIds or {}
    self._reportedErrorMailIds = Addon.MailInbox and Addon.MailInbox._reportedErrorMailIds or {}
    self._notifiedMailIds = Addon.MailInbox and Addon.MailInbox._notifiedMailIds or {}
    self._txSeq = self._txSeq or 0

    if not self._eventsRegistered then
        EVENT_MANAGER:RegisterForEvent(LISTENER_OPEN_MAILBOX, EVENT_MAIL_OPEN_MAILBOX, function()
            self:OnMailboxOpened()
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_CLOSE_MAILBOX, EVENT_MAIL_CLOSE_MAILBOX, function()
            self:OnMailboxClosed()
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_SEND_SUCCESS, EVENT_MAIL_SEND_SUCCESS, function(_, playerName)
            self:OnMailSendSuccess(playerName)
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_SEND_FAILED, EVENT_MAIL_SEND_FAILED, function(_, reason)
            self:OnMailSendFailed(reason)
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_INBOX_UPDATE, EVENT_MAIL_INBOX_UPDATE, function()
            self:ScanInbox()
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_MAIL_READABLE, EVENT_MAIL_READABLE, function(_, mailId)
            self:OnMailReadable(mailId)
        end)
        EVENT_MANAGER:RegisterForEvent(LISTENER_MAIL_REMOVED, EVENT_MAIL_REMOVED, function(_, mailId)
            self:OnMailRemoved(mailId)
        end)
        self._eventsRegistered = true
    end

    if not self._repoListenerAdded and Addon.QuestRepository and Addon.QuestRepository.RegisterListener then
        Addon.QuestRepository:RegisterListener(function(evType, payload)
            if evType == "QUEST_COMPLETED" and type(payload) == "table" then
                if Addon.QuestRepository:GetSetting("autoSendCompletionMail")
                    and payload.role == Addon.Constants.QUEST_ROLE.RECEIVED
                    and not payload.isTutorial
                    and not payload.isCoopCopy
                    and not payload.completionReported then
                    local sender = self:NormalizeDisplayName(payload.senderDisplayName)
                    if sender ~= "" then
                        local ok, errKey = self:SendCompletionReport(payload)
                        if not ok and errKey then
                            self._failedReportKeys[tostring(payload.id) .. ":completed"] = true
                            self:NotifySendError(sender, errKey, nil, {
                                questId = payload.id,
                                kind = "completed",
                                title = payload.title,
                            })
                        end
                    end
                end
            elseif evType == "QUEST_REJECTED" and type(payload) == "table" then
                if payload.role == Addon.Constants.QUEST_ROLE.RECEIVED
                    and not payload.isTutorial
                    and not payload.isCoopCopy then
                    local sender = self:NormalizeDisplayName(payload.senderDisplayName)
                    if sender ~= "" then
                        local ok, errKey = self:SendRejectionReport(payload)
                        if not ok and errKey then
                            self:NotifySendError(sender, errKey)
                        end
                    end
                end
            elseif evType == "QUEST_ACCEPTED" and type(payload) == "table" then
                if payload.role == Addon.Constants.QUEST_ROLE.RECEIVED
                    and not payload.isTutorial
                    and not payload.isCoopCopy then
                    local sender = self:NormalizeDisplayName(payload.senderDisplayName)
                    if sender ~= "" then
                        local ok, errKey = self:SendAcceptanceReport(payload)
                        if not ok and errKey then
                            self:NotifySendError(sender, errKey)
                        end
                    end
                end
            elseif evType == "QUEST_FAILED" and type(payload) == "table" then
                if Addon.QuestRepository:GetSetting("autoSendCompletionMail")
                    and Addon.QuestRepository:GetQuestLifecycle(payload) == Addon.Constants.QUEST_LIFECYCLE.RECEIVED
                    and not payload.isTutorial
                    and not payload.isCoopCopy
                    and not payload.failureReported then
                    local sender = self:NormalizeDisplayName(payload.senderDisplayName)
                    if sender ~= "" then
                        local ok, errKey = self:SendFailureReport(payload)
                        if not ok and errKey then
                            self._failedReportKeys[tostring(payload.id) .. ":failed"] = true
                            self:NotifySendError(sender, errKey, nil, {
                                questId = payload.id,
                                kind = "failed",
                                title = payload.title,
                            })
                        end
                    end
                end
            elseif evType == "QUEST_RESET" and type(payload) == "table" and payload.id then
                self:ClearReportState(payload.id)
            end
        end)
        self._repoListenerAdded = true
    end

    self.isInitialized = true
    self:RetryPendingReports("login")
end

function MailTransport:RegisterListener(fn)
    if type(fn) ~= "function" then return end
    self._listeners = self._listeners or {}
    table.insert(self._listeners, fn)
end

function MailTransport:NotifyListeners(eventType, payload)
    if not self._listeners then return end
    for _, fn in ipairs(self._listeners) do
        fn(eventType, payload)
    end
end

function MailTransport:GetMaxBodyLength()
    return (type(MAIL_MAX_BODY_CHARACTERS) == "number" and MAIL_MAX_BODY_CHARACTERS > 0)
        and MAIL_MAX_BODY_CHARACTERS
        or DEFAULT_MAX_BODY_CHARS
end

function MailTransport:GetMaxMailParts()
    return MAX_MAIL_PARTS
end

function MailTransport:GetMaxTotalBodyChars()
    local chunkSize = math.max(1, self:GetMaxBodyLength() - PART_HEADER_RESERVE)
    return chunkSize * MAX_MAIL_PARTS
end

function MailTransport:GenerateTxId(seedText)
    self._txSeq = (self._txSeq or 0) + 1
    local hash = 0
    if Addon.ShareCodec and Addon.ShareCodec.ComputeCRC16 and type(seedText) == "string" then
        hash = Addon.ShareCodec:ComputeCRC16(seedText) or 0
    end
    local ts = GetTimeStamp()
    local mixed = (hash + ts + self._txSeq * 7919) % 65536
    return string.format("%04X", mixed)
end

function MailTransport:ComposeQuestMailBody(roleMessage, questCode)
    local code = type(questCode) == "string" and questCode:gsub("^%s+", ""):gsub("%s+$", "") or ""
    local msg = type(roleMessage) == "string" and roleMessage:gsub("^%s+", ""):gsub("%s+$", "") or ""
    local body = (msg ~= "") and (msg .. "\n\n" .. code) or code
    local maxLen = self:GetMaxBodyLength()
    return body, #body, maxLen, (#body <= maxLen)
end

function MailTransport:BuildQuestMailPackets(roleMessage, questCode, title, options)
    local fullBody, len, maxLen, fitsSingle = self:ComposeQuestMailBody(roleMessage, questCode)
    local cleanTitle = (type(title) == "string" and title ~= "") and title or "RPQuest"
    local isCoop = type(options) == "table" and options.isCoop == true
    local singlePrefix = isCoop and COOP_SUBJECT_PREFIX or QUEST_SUBJECT_PREFIX
    local multiFmt = isCoop and "[RPQuest:Coop %d/%d] %s" or "[RPQuest %d/%d] %s"

    if fitsSingle then
        return {
            packets = {
                {
                    subject = singlePrefix .. cleanTitle,
                    body = fullBody,
                },
            },
            totalLen = len,
            maxLen = maxLen,
            partCount = 1,
            maxParts = MAX_MAIL_PARTS,
            maxTotalChars = maxLen,
            fits = true,
        }
    end

    local chunkSize = math.max(1, maxLen - PART_HEADER_RESERVE)
    local totalParts = math.ceil(len / chunkSize)
    local maxTotalChars = chunkSize * MAX_MAIL_PARTS

    if totalParts > MAX_MAIL_PARTS then
        return {
            packets = {},
            totalLen = len,
            maxLen = maxLen,
            partCount = totalParts,
            maxParts = MAX_MAIL_PARTS,
            maxTotalChars = maxTotalChars,
            fits = false,
        }
    end

    local txId = self:GenerateTxId(fullBody)
    local packets = {}
    for i = 1, totalParts do
        local startIdx = (i - 1) * chunkSize + 1
        local endIdx = math.min(len, i * chunkSize)
        local chunk = string.sub(fullBody, startIdx, endIdx)
        table.insert(packets, {
            subject = string.format(multiFmt, i, totalParts, cleanTitle),
            body = string.format("RPQP:%s:%d/%d\n%s", txId, i, totalParts, chunk),
        })
    end

    return {
        packets = packets,
        totalLen = len,
        maxLen = maxLen,
        partCount = totalParts,
        maxParts = MAX_MAIL_PARTS,
        maxTotalChars = maxTotalChars,
        fits = true,
    }
end

function MailTransport:NormalizeDisplayName(rawName)
    return Addon.QuestRepository:NormalizeAccountName(rawName)
end

function MailTransport:IsSelfRecipient(recipient)
    local normRecipient = self:NormalizeDisplayName(recipient)
    if normRecipient == "" then
        return false
    end
    local selfName = self:NormalizeDisplayName(GetDisplayName())
    return selfName ~= "" and normRecipient:lower() == selfName:lower()
end

function MailTransport:ParseRecipients(rawInput)
    if type(rawInput) ~= "string" then
        return {}, "ERR_MAIL_NO_RECIPIENTS"
    end

    local first, firstKey
    for token in string.gmatch(rawInput, "[^,;\r\n]+") do
        local clean = self:NormalizeDisplayName(token)
        if clean ~= "" then
            local key = clean:lower()
            if not first then
                first = clean
                firstKey = key
            elseif key ~= firstKey then
                return {}, "ERR_MAIL_TOO_MANY_RECIPIENTS"
            end
        end
    end

    if not first then
        return {}, "ERR_MAIL_NO_RECIPIENTS"
    end
    return { first }, nil
end

function MailTransport:IsNativeMailboxOpen()
    return SCENE_MANAGER:IsShowing("mailInbox")
        or SCENE_MANAGER:IsShowing("mailSend")
        or false
end

function MailTransport:IsMailboxReady()
    return self._isMailboxOpen or self:IsNativeMailboxOpen()
end

function MailTransport:EnsureMailboxOpen(forceRequest)
    if forceRequest or not self:IsMailboxReady() then
        RequestOpenMailbox()
        self._openedMailbox = true
    end
end

function MailTransport:CloseMailboxIfOwned()
    if self._openedMailbox and not self._isSending and not self:IsNativeMailboxOpen() then
        CloseMailbox()
        self._openedMailbox = false
        self._isMailboxOpen = false
    end
end

function MailTransport:ScheduleSendTimeout(delayMs, gen, doneCount)
    zo_callLater(function()
        if not self._isSending then return end
        if self._sendGen ~= gen or self._sendDone ~= doneCount then return end
        if self._waitingForMailboxOpen then
            self:AbortSendQueue("MAILBOX_OPEN_TIMEOUT")
        else
            self:OnMailSendFailed("TIMEOUT")
        end
    end, delayMs)
end

function MailTransport:FormatSendFailureMessage(to, reason, partialInfo, reportInfo)
    local detail
    if reason == MAIL_SEND_RESULT_CANT_SEND_TO_SELF or reason == "ERR_MAIL_SELF_RECIPIENT" then
        detail = Addon.Locale:Get("ERR_MAIL_SELF_RECIPIENT")
    elseif reason == "MAILBOX_OPEN_TIMEOUT" then
        detail = Addon.Locale:Get("ERR_MAIL_MAILBOX_TIMEOUT")
    elseif reason == "MAILBOX_CLOSED" then
        detail = Addon.Locale:Get("ERR_MAIL_MAILBOX_CLOSED")
    elseif reason == "TIMEOUT" then
        detail = Addon.Locale:Get("ERR_MAIL_SEND_TIMEOUT")
    elseif type(reason) == "number" then
        local esoMsg = GetString("SI_SENDMAILRESULT", reason)
        detail = (type(esoMsg) == "string" and esoMsg ~= "") and esoMsg or ("Error " .. tostring(reason))
    elseif type(reason) == "string" and reason ~= "" then
        detail = Addon.Locale:Get(reason)
    else
        detail = Addon.Locale:Get("ERR_MAIL_API_UNAVAILABLE")
    end
    local target = (type(to) == "string" and to ~= "") and to or "?"
    if type(reportInfo) == "table" then
        local title = (type(reportInfo.title) == "string" and reportInfo.title ~= "") and reportInfo.title or "RPQuest"
        return Addon.Locale:Get("ALERT_MAIL_REPORT_SEND_FAILED", title, target, detail)
    end
    if type(partialInfo) == "table" then
        return Addon.Locale:Get(
            "ALERT_MAIL_SEND_PARTIAL_FAILED",
            partialInfo.failedPart,
            partialInfo.totalParts,
            target,
            partialInfo.delivered,
            detail
        )
    end
    return Addon.Locale:Get("ALERT_MAIL_SEND_FAILED", target, detail)
end

function MailTransport:NotifySendError(to, reason, partialInfo, reportInfo)
    if reason == MAIL_SEND_RESULT_CANCELED then
        return
    end
    local message = self:FormatSendFailureMessage(to, reason, partialInfo, reportInfo)
    if Addon.Announcements and Addon.Announcements.ShowAlert then
        Addon.Announcements:ShowAlert(message, true)
    end
    self:NotifyListeners("MAIL_SEND_ERROR", {
        to = to,
        reason = reason,
        message = message,
        partialInfo = partialInfo,
        questId = type(reportInfo) == "table" and reportInfo.questId or nil,
        reportKind = type(reportInfo) == "table" and reportInfo.kind or nil,
    })
end

function MailTransport:StartSendQueue(forceWaitForOpen)
    self._sendGen = (self._sendGen or 0) + 1
    if not forceWaitForOpen and self:IsMailboxReady() then
        self._waitingForMailboxOpen = false
        self:DispatchNextQueuedMail()
        return
    end
    self._waitingForMailboxOpen = true
    local firstItem = self._sendQueue[1]
    if firstItem then
        self._currentSendTarget = firstItem.to
        self:NotifyListeners("MAIL_SEND_PROGRESS", {
            current = self._sendDone + 1,
            total = self._sendTotal,
            to = firstItem.to,
        })
    end
    self:ScheduleSendTimeout(MAILBOX_OPEN_TIMEOUT_MS, self._sendGen, self._sendDone)
    self:EnsureMailboxOpen(forceWaitForOpen)
end

function MailTransport:OnMailboxOpened()
    self._isMailboxOpen = true
    if self._isSending and self._waitingForMailboxOpen then
        self._waitingForMailboxOpen = false
        self:DispatchNextQueuedMail()
        return
    end
    self:RetryPendingReports("mailbox")
end

function MailTransport:OnMailboxClosed()
    self._isMailboxOpen = false
    self._openedMailbox = false
    if self._isSending then
        self:AbortSendQueue("MAILBOX_CLOSED")
    end
    if Addon.MailInbox and Addon.MailInbox.OnMailboxClosed then
        Addon.MailInbox:OnMailboxClosed()
    end
end

function MailTransport:FinalizeCoopSendState()
    local state = self._coopSendState
    self._coopSendState = nil
    if type(state) == "table" and state.questId and type(state.deliveredPartners) == "table" and #state.deliveredPartners > 0 then
        Addon.QuestRepository:RecordCoopPartners(state.questId, state.deliveredPartners)
        self:NotifyListeners("MAIL_COOP_SHARED", {
            questId = state.questId,
            partners = state.deliveredPartners,
        })
    end
end

function MailTransport:AbortSendQueue(reason)
    if not self._isSending then return end
    if self._coopSendState then
        if self._currentSendItem and self._currentSendItem.coopAccountKey then
            self._coopSendState.failedAccounts[self._currentSendItem.coopAccountKey] = true
        end
        for _, queued in ipairs(self._sendQueue) do
            if queued.coopAccountKey then
                self._coopSendState.failedAccounts[queued.coopAccountKey] = true
            end
        end
    end
    local failedReports = {}
    local function collectReport(item)
        if not item then return end
        if item.completionQuestId then
            table.insert(failedReports, {
                questId = item.completionQuestId,
                kind = "completed",
                title = item.questTitle,
                to = item.to,
            })
        elseif item.failureQuestId then
            table.insert(failedReports, {
                questId = item.failureQuestId,
                kind = "failed",
                title = item.questTitle,
                to = item.to,
            })
        end
    end
    collectReport(self._currentSendItem)
    for _, queued in ipairs(self._sendQueue) do
        collectReport(queued)
    end
    local remaining = #self._sendQueue + (self._currentSendItem and 1 or 0)
    if remaining > 0 then
        self._sendFailCount = self._sendFailCount + remaining
        self._sendDone = self._sendDone + remaining
    end
    local target = (self._currentSendItem and self._currentSendItem.to) or self._currentSendTarget
    self._sendQueue = {}
    self._currentSendItem = nil
    self._currentSendTarget = nil
    self._waitingForMailboxOpen = false
    self._isSending = false
    self._sendGen = (self._sendGen or 0) + 1
    self:FinalizeCoopSendState()
    if #failedReports > 0 then
        self._failedReportKeys = self._failedReportKeys or {}
        for _, rep in ipairs(failedReports) do
            self._failedReportKeys[tostring(rep.questId) .. ":" .. rep.kind] = true
            self:NotifySendError(rep.to or target, reason, nil, rep)
        end
    else
        self:NotifySendError(target, reason)
    end
    self:NotifyListeners("MAIL_SEND_COMPLETE", {
        total = self._sendTotal,
        sent = self._sendSuccessCount,
        failed = self._sendFailCount,
    })
end

function MailTransport:SendQuestToRecipients(quest, rawRecipients, roleMessage)
    if type(quest) ~= "table" then
        return false, "ERR_INVALID_CODE"
    end
    if self._isSending then
        return false, "ERR_MAIL_SEND_IN_PROGRESS"
    end
    if not Addon.QuestRepository:HasPlayableObjectives(quest) then
        return false, "ERR_MISSING_TARGET"
    end
    if Addon.QuestRepository:HasMissingDiscoveryMessage(quest) then
        return false, "ERR_DISCOVERY_MISSING_MSG"
    end

    local recipients, recErr = self:ParseRecipients(rawRecipients)
    if recErr then
        return false, recErr
    end
    if self:IsSelfRecipient(recipients[1]) then
        return false, "ERR_MAIL_SELF_RECIPIENT"
    end

    if type(quest.senderCharacterName) ~= "string" or quest.senderCharacterName == "" then
        local playerChar = Addon.QuestRepository:GetPlayerCharacterName()
        if playerChar ~= "" then
            quest.senderCharacterName = playerChar
            if Addon.QuestRepository._shareCodeCache then
                Addon.QuestRepository._shareCodeCache[quest.id] = nil
            end
        end
    end

    local questCode, exportErr = Addon.QuestRepository:ExportQuestToCode(quest.id)
    if not questCode or questCode == "" then
        return false, exportErr or "ERR_INVALID_CODE"
    end

    local plan = self:BuildQuestMailPackets(roleMessage, questCode, quest.title)
    if not plan.fits then
        return false, "ERR_MAIL_BODY_TOO_LONG", plan.totalLen, plan.maxTotalChars
    end

    self._sendQueue = {}
    for _, to in ipairs(recipients) do
        local numPackets = #plan.packets
        for idx, pkt in ipairs(plan.packets) do
            table.insert(self._sendQueue, {
                to = to,
                subject = pkt.subject,
                body = pkt.body,
                sentQuestId = (idx == numPackets) and quest.id or nil,
            })
        end
    end

    self._isSending = true
    self._currentSendItem = nil
    self._sendTotal = #self._sendQueue
    self._sendDone = 0
    self._sendSuccessCount = 0
    self._sendFailCount = 0

    self:StartSendQueue()
    return true, nil, plan.totalLen, plan.maxTotalChars
end

local function BuildCurrentGroupCharacterByAccount(self)
    local byAccount = {}
    if not IsUnitGrouped("player") then
        return byAccount
    end
    local groupSize = tonumber(GetGroupSize()) or 0
    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if type(unitTag) == "string" and unitTag ~= "" and not IsGroupCompanionUnitTag(unitTag) and not AreUnitsEqual(unitTag, "player") then
            local acc = self:NormalizeDisplayName(GetUnitDisplayName(unitTag))
            if acc ~= "" then
                local charName = Addon.QuestRepository:NormalizeCharacterName(GetUnitName(unitTag))
                if charName ~= "" then
                    byAccount[acc:lower()] = charName
                end
            end
        end
    end
    return byAccount
end

function MailTransport:CollectCoopGroupPartners()
    if not IsUnitGrouped("player") then
        return nil, "ERR_COOP_NOT_GROUPED"
    end

    local coopCfg = Addon.Constants.COOP or {}
    local maxGroupSize = coopCfg.MAX_GROUP_SIZE or 4
    local maxPartners = coopCfg.MAX_PARTNERS or 3

    local groupSize = tonumber(GetGroupSize()) or 0
    local humanCount = 0
    local partners = {}
    local seen = {}

    for i = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(i)
        if type(unitTag) == "string" and unitTag ~= "" and not IsGroupCompanionUnitTag(unitTag) then
            humanCount = humanCount + 1
            if humanCount > maxGroupSize then
                return nil, "ERR_COOP_GROUP_TOO_LARGE"
            end
            if not AreUnitsEqual(unitTag, "player") and IsUnitOnline(unitTag) then
                local rawCharName = GetUnitName(unitTag)
                local charName = Addon.QuestRepository:NormalizeCharacterName(rawCharName)
                local acc = self:NormalizeDisplayName(GetUnitDisplayName(unitTag))
                local accKey = acc:lower()
                if acc ~= "" and not self:IsSelfRecipient(acc) and not seen[accKey] then
                    if #partners >= maxPartners then
                        return nil, "ERR_COOP_TOO_MANY_PARTNERS"
                    end
                    seen[accKey] = true
                    table.insert(partners, {
                        accountName = acc,
                        characterName = (charName ~= "" and charName or acc),
                        unitTag = unitTag,
                    })
                end
            end
        end
    end

    if #partners == 0 then
        return nil, "ERR_COOP_NO_PARTNERS_ONLINE"
    end
    return partners, nil
end

function MailTransport:ParseCoopRecipients(rawInput)
    local tokens = {}
    if type(rawInput) == "string" then
        local separated = rawInput:gsub("%s+@", ",@")
        for token in string.gmatch(separated, "[^,;\r\n]+") do
            table.insert(tokens, token)
        end
    elseif type(rawInput) == "table" then
        for _, item in ipairs(rawInput) do
            if type(item) == "string" then
                table.insert(tokens, item)
            elseif type(item) == "table" and type(item.accountName) == "string" then
                table.insert(tokens, item.accountName)
            end
        end
    else
        return nil, "ERR_MAIL_NO_RECIPIENTS"
    end

    local coopCfg = Addon.Constants.COOP or {}
    local maxPartners = coopCfg.MAX_PARTNERS or 3
    local groupChars = BuildCurrentGroupCharacterByAccount(self)
    local partners = {}
    local seen = {}

    for _, rawToken in ipairs(tokens) do
        local clean = self:NormalizeDisplayName(rawToken)
        if clean ~= "" then
            if self:IsSelfRecipient(clean) then
                return nil, "ERR_MAIL_SELF_RECIPIENT"
            end
            local key = clean:lower()
            if not seen[key] then
                if #partners >= maxPartners then
                    return nil, "ERR_COOP_TOO_MANY_PARTNERS"
                end
                seen[key] = true
                local knownChar = groupChars[key]
                table.insert(partners, {
                    accountName = clean,
                    characterName = (type(knownChar) == "string" and knownChar ~= "") and knownChar or clean,
                })
            end
        end
    end

    if #partners == 0 then
        return nil, "ERR_MAIL_NO_RECIPIENTS"
    end
    return partners, nil
end

local function EnqueueCoopQuestToPartners(self, quest, partners)
    local questCode, exportErr = Addon.QuestRepository:ExportQuestToCode(quest.id)
    if not questCode or questCode == "" then
        return false, exportErr or "ERR_INVALID_CODE"
    end

    local plan = self:BuildQuestMailPackets("", questCode, quest.title, { isCoop = true })
    if not plan.fits then
        return false, "ERR_MAIL_BODY_TOO_LONG"
    end

    self._sendQueue = {}
    self._coopSendState = {
        questId = quest.id,
        failedAccounts = {},
        deliveredPartners = {},
    }
    local numPackets = #plan.packets
    for _, partner in ipairs(partners) do
        local accKey = partner.accountName:lower()
        for idx, pkt in ipairs(plan.packets) do
            table.insert(self._sendQueue, {
                to = partner.accountName,
                subject = pkt.subject,
                body = pkt.body,
                coopAccountKey = accKey,
                coopPartner = (idx == numPackets) and {
                    accountName = partner.accountName,
                    characterName = partner.characterName,
                } or nil,
            })
        end
    end

    self._isSending = true
    self._currentSendItem = nil
    self._sendTotal = #self._sendQueue
    self._sendDone = 0
    self._sendSuccessCount = 0
    self._sendFailCount = 0

    self:StartSendQueue()
    return true, nil, partners
end

local function ValidateCoopQuestShareable(self, quest)
    if type(quest) ~= "table" then
        return false, "ERR_INVALID_CODE"
    end
    if self._isSending then
        return false, "ERR_MAIL_SEND_IN_PROGRESS"
    end
    local canShare, shareErr = Addon.QuestRepository:CanShareQuestCoop(quest)
    if not canShare then
        return false, shareErr
    end
    if not Addon.QuestRepository:HasPlayableObjectives(quest) then
        return false, "ERR_MISSING_TARGET"
    end
    if Addon.QuestRepository:HasMissingDiscoveryMessage(quest) then
        return false, "ERR_DISCOVERY_MISSING_MSG"
    end
    return true, nil
end

function MailTransport:SendCoopQuestToGroup(quest)
    local valid, valErr = ValidateCoopQuestShareable(self, quest)
    if not valid then
        return false, valErr
    end

    local partners, grpErr = self:CollectCoopGroupPartners()
    if not partners then
        return false, grpErr
    end

    return EnqueueCoopQuestToPartners(self, quest, partners)
end

function MailTransport:SendCoopQuestToAccounts(quest, rawRecipients)
    local valid, valErr = ValidateCoopQuestShareable(self, quest)
    if not valid then
        return false, valErr
    end

    local partners, parseErr = self:ParseCoopRecipients(rawRecipients)
    if not partners then
        return false, parseErr
    end

    return EnqueueCoopQuestToPartners(self, quest, partners)
end

function MailTransport:DispatchNextQueuedMail()
    if not self._isSending then return end

    local nextItem = table.remove(self._sendQueue, 1)
    if not nextItem then
        self._isSending = false
        self._currentSendItem = nil
        self._currentSendTarget = nil
        self._waitingForMailboxOpen = false
        local summary = {
            total = self._sendTotal,
            sent = self._sendSuccessCount,
            failed = self._sendFailCount,
        }
        self:FinalizeCoopSendState()
        self:CloseMailboxIfOwned()
        self:NotifyListeners("MAIL_SEND_COMPLETE", summary)
        return
    end

    self._currentSendItem = nextItem
    self._currentSendTarget = nextItem.to
    self:NotifyListeners("MAIL_SEND_PROGRESS", {
        current = self._sendDone + 1,
        total = self._sendTotal,
        to = nextItem.to,
    })
    self:ScheduleSendTimeout(MAIL_SEND_TIMEOUT_MS, self._sendGen, self._sendDone)
    SendMail(nextItem.to, nextItem.subject, nextItem.body)
end

function MailTransport:EnqueueResultMail(quest, subjectPrefix, code, resultType)
    if type(quest) == "table" and quest.isCoopCopy == true then
        return false, "ERR_COOP_NOT_ALLOWED"
    end
    local recipient = self:NormalizeDisplayName(quest.senderDisplayName)
    if recipient == "" then
        return false, "ERR_MAIL_NO_RECIPIENTS"
    end
    if self:IsSelfRecipient(recipient) then
        return false, "ERR_MAIL_SELF_RECIPIENT"
    end

    local kind = resultType
    if type(resultType) == "boolean" then
        kind = resultType and "rejected" or "completed"
    end

    local body = code
    if (kind == "accepted" or kind == "completed")
        and Addon.WorldProfile
        and Addon.WorldProfile.CaptureAndEncode then
        local profileCode = Addon.WorldProfile:CaptureAndEncode()
        if type(profileCode) == "string" and profileCode ~= "" then
            local combined = code .. "\n" .. profileCode
            if #combined <= self:GetMaxBodyLength() then
                body = combined
            end
        end
    end

    local item = {
        to = recipient,
        subject = subjectPrefix .. (quest.title or "RPQuest"),
        body = body,
        questTitle = quest.title or "RPQuest",
        completionQuestId = (kind == "completed") and quest.id or nil,
        rejectionQuestId = (kind == "rejected") and quest.id or nil,
        acceptanceQuestId = (kind == "accepted") and quest.id or nil,
        failureQuestId = (kind == "failed") and quest.id or nil,
    }

    if self._isSending then
        table.insert(self._sendQueue, item)
        self._sendTotal = self._sendTotal + 1
        return true
    end

    self._sendQueue = { item }
    self._isSending = true
    self._currentSendItem = nil
    self._sendTotal = 1
    self._sendDone = 0
    self._sendSuccessCount = 0
    self._sendFailCount = 0

    self:StartSendQueue()
    return true
end

function MailTransport:SendCompletionReport(quest)
    if type(quest) ~= "table" or quest.isTutorial or not quest.completed then
        return false, "ERR_INVALID_CODE"
    end
    local rpqc1Code, err = Addon.QuestRepository:ExportCompletionCode(quest.id)
    if not rpqc1Code or rpqc1Code == "" then
        return false, err or "ERR_INVALID_CODE"
    end
    return self:EnqueueResultMail(quest, COMPLETION_SUBJECT_PREFIX, rpqc1Code, "completed")
end

function MailTransport:SendRejectionReport(quest)
    if type(quest) ~= "table" or quest.isTutorial then
        return false, "ERR_INVALID_CODE"
    end
    local rpqc1Code, err = Addon.QuestRepository:ExportRejectionCode(quest)
    if not rpqc1Code or rpqc1Code == "" then
        return false, err or "ERR_INVALID_CODE"
    end
    return self:EnqueueResultMail(quest, REJECTION_SUBJECT_PREFIX, rpqc1Code, "rejected")
end

function MailTransport:SendAcceptanceReport(quest)
    if type(quest) ~= "table" or quest.isTutorial then
        return false, "ERR_INVALID_CODE"
    end
    local rpqc1Code, err = Addon.QuestRepository:ExportAcceptanceCode(quest)
    if not rpqc1Code or rpqc1Code == "" then
        return false, err or "ERR_INVALID_CODE"
    end
    return self:EnqueueResultMail(quest, ACCEPTANCE_SUBJECT_PREFIX, rpqc1Code, "accepted")
end

function MailTransport:SendFailureReport(quest)
    if type(quest) ~= "table" or quest.isTutorial or not quest.failed then
        return false, "ERR_INVALID_CODE"
    end
    local rpqc1Code, err = Addon.QuestRepository:ExportFailureCode(quest)
    if not rpqc1Code or rpqc1Code == "" then
        return false, err or "ERR_INVALID_CODE"
    end
    return self:EnqueueResultMail(quest, FAILURE_SUBJECT_PREFIX, rpqc1Code, "failed")
end

function MailTransport:SendWorldProfile(rawRecipient)
    if self._isSending then
        return false, "ERR_MAIL_SEND_IN_PROGRESS"
    end
    if not Addon.WorldProfile or not Addon.WorldProfile.CaptureAndEncode then
        return false, "ERR_INVALID_CODE"
    end

    local recipients, recErr = self:ParseRecipients(rawRecipient)
    if recErr then
        return false, recErr
    end
    if self:IsSelfRecipient(recipients[1]) then
        return false, "ERR_MAIL_SELF_RECIPIENT"
    end

    local profileCode, snapshotOrErr = Addon.WorldProfile:CaptureAndEncode()
    if not profileCode or profileCode == "" then
        return false, snapshotOrErr or "ERR_INVALID_CODE"
    end
    if #profileCode > self:GetMaxBodyLength() then
        return false, "ERR_MAIL_BODY_TOO_LONG"
    end

    local charName = (type(snapshotOrErr) == "table" and snapshotOrErr.characterName ~= "")
        and snapshotOrErr.characterName
        or "WorldProfile"

    self._sendQueue = {
        {
            to = recipients[1],
            subject = PROFILE_SUBJECT_PREFIX .. charName,
            body = profileCode,
            isWorldProfile = true,
        },
    }
    self._isSending = true
    self._currentSendItem = nil
    self._sendTotal = 1
    self._sendDone = 0
    self._sendSuccessCount = 0
    self._sendFailCount = 0

    self:StartSendQueue()
    return true
end

function MailTransport:ClearReportState(questId, kind)
    if not questId then return end
    local idStr = tostring(questId)
    local kinds = kind and { kind } or { "completed", "failed" }
    self._failedReportKeys = self._failedReportKeys or {}
    self._autoRetriedReportKeys = self._autoRetriedReportKeys or {}
    for _, k in ipairs(kinds) do
        local key = idStr .. ":" .. k
        self._failedReportKeys[key] = nil
        self._autoRetriedReportKeys["login:" .. key] = nil
        self._autoRetriedReportKeys["mailbox:" .. key] = nil
    end
end

function MailTransport:GetPendingReportKind(quest)
    if type(quest) ~= "table" or quest.isTutorial or quest.isCoopCopy then
        return nil
    end
    if Addon.QuestRepository:GetQuestLifecycle(quest) ~= Addon.Constants.QUEST_LIFECYCLE.RECEIVED then
        return nil
    end
    local sender = self:NormalizeDisplayName(quest.senderDisplayName)
    if sender == "" or self:IsSelfRecipient(sender) then
        return nil
    end
    if quest.completed and not quest.completionReported then
        return "completed"
    end
    if not quest.completed and quest.failed and not quest.failureReported then
        return "failed"
    end
    return nil
end

function MailTransport:HasFailedReport(quest)
    local kind = self:GetPendingReportKind(quest)
    if not kind then
        return false
    end
    local key = tostring(quest.id) .. ":" .. kind
    return self._failedReportKeys ~= nil and self._failedReportKeys[key] == true
end

function MailTransport:CanResendPendingReport(quest)
    return self:HasFailedReport(quest)
end

function MailTransport:ResendPendingReport(quest)
    local kind = self:GetPendingReportKind(quest)
    if not kind then
        return false, "ERR_INVALID_CODE"
    end
    if self._isSending then
        return false, "ERR_MAIL_SEND_IN_PROGRESS"
    end
    local sender = self:NormalizeDisplayName(quest.senderDisplayName)
    local ok, errKey
    if kind == "completed" then
        ok, errKey = self:SendCompletionReport(quest)
    else
        ok, errKey = self:SendFailureReport(quest)
    end
    if not ok then
        self._failedReportKeys = self._failedReportKeys or {}
        self._failedReportKeys[tostring(quest.id) .. ":" .. kind] = true
        self:NotifySendError(sender, errKey, nil, {
            questId = quest.id,
            kind = kind,
            title = quest.title,
        })
    end
    return ok, errKey
end

function MailTransport:RetryPendingReports(trigger)
    if self._isSending then
        return 0
    end
    if not Addon.QuestRepository or not Addon.QuestRepository:GetSetting("autoSendCompletionMail") then
        return 0
    end
    local pending = Addon.QuestRepository.GetPendingReports and Addon.QuestRepository:GetPendingReports() or {}
    if #pending == 0 then
        return 0
    end

    self._failedReportKeys = self._failedReportKeys or {}
    self._autoRetriedReportKeys = self._autoRetriedReportKeys or {}
    local tag = tostring(trigger or "auto")
    local attempted = 0

    for _, entry in ipairs(pending) do
        local quest = entry.quest
        local kind = entry.kind
        local sender = self:NormalizeDisplayName(quest.senderDisplayName)
        if sender ~= "" and not self:IsSelfRecipient(sender) then
            local key = tostring(quest.id) .. ":" .. kind
            local retryKey = tag .. ":" .. key
            if not self._autoRetriedReportKeys[retryKey] then
                self._autoRetriedReportKeys[retryKey] = true
                attempted = attempted + 1
                local ok, errKey
                if kind == "completed" then
                    ok, errKey = self:SendCompletionReport(quest)
                else
                    ok, errKey = self:SendFailureReport(quest)
                end
                if not ok and errKey then
                    self._failedReportKeys[key] = true
                    self:NotifySendError(sender, errKey, nil, {
                        questId = quest.id,
                        kind = kind,
                        title = quest.title,
                    })
                end
            end
        end
    end

    return attempted
end

function MailTransport:OnMailSendSuccess(_playerName)
    if not self._isSending then return end
    if self._currentSendItem and self._currentSendItem.completionQuestId then
        local qId = self._currentSendItem.completionQuestId
        self:ClearReportState(qId, "completed")
        Addon.QuestRepository:MarkCompletionReported(qId)
        self:NotifyListeners("MAIL_COMPLETION_SENT", {
            questId = qId,
            to = self._currentSendItem.to,
        })
    elseif self._currentSendItem and self._currentSendItem.failureQuestId then
        local qId = self._currentSendItem.failureQuestId
        self:ClearReportState(qId, "failed")
        Addon.QuestRepository:MarkFailureReported(qId)
        self:NotifyListeners("MAIL_FAILURE_SENT", {
            questId = qId,
            to = self._currentSendItem.to,
        })
    elseif self._currentSendItem and self._currentSendItem.isWorldProfile then
        self:NotifyListeners("MAIL_WORLD_PROFILE_SENT", {
            to = self._currentSendItem.to,
        })
    elseif self._currentSendItem and self._currentSendItem.coopPartner and self._coopSendState then
        local accKey = self._currentSendItem.coopAccountKey
        if not accKey or not self._coopSendState.failedAccounts[accKey] then
            table.insert(self._coopSendState.deliveredPartners, self._currentSendItem.coopPartner)
        end
    elseif self._currentSendItem and self._currentSendItem.sentQuestId and (self._sendFailCount or 0) == 0 then
        Addon.QuestRepository:MarkPreparedQuestSent(self._currentSendItem.sentQuestId, self._currentSendItem.to)
    end
    self._currentSendItem = nil
    self._sendDone = self._sendDone + 1
    self._sendSuccessCount = self._sendSuccessCount + 1
    self:DispatchNextQueuedMail()
end

function MailTransport:OnMailSendFailed(reason)
    if not self._isSending then return end
    if reason == MAIL_SEND_RESULT_MAILBOX_NOT_OPEN and self._currentSendItem and not self._currentSendItem._retriedMailbox then
        self._currentSendItem._retriedMailbox = true
        table.insert(self._sendQueue, 1, self._currentSendItem)
        self._currentSendItem = nil
        self._isMailboxOpen = false
        self:StartSendQueue(true)
        return
    end
    if self._currentSendItem and self._currentSendItem.coopAccountKey and self._coopSendState then
        self._coopSendState.failedAccounts[self._currentSendItem.coopAccountKey] = true
    end
    local failedItem = self._currentSendItem
    local reportInfo = nil
    if failedItem and failedItem.completionQuestId then
        self._failedReportKeys = self._failedReportKeys or {}
        self._failedReportKeys[tostring(failedItem.completionQuestId) .. ":completed"] = true
        reportInfo = {
            questId = failedItem.completionQuestId,
            kind = "completed",
            title = failedItem.questTitle,
        }
    elseif failedItem and failedItem.failureQuestId then
        self._failedReportKeys = self._failedReportKeys or {}
        self._failedReportKeys[tostring(failedItem.failureQuestId) .. ":failed"] = true
        reportInfo = {
            questId = failedItem.failureQuestId,
            kind = "failed",
            title = failedItem.questTitle,
        }
    end
    local target = (failedItem and failedItem.to) or self._currentSendTarget
    local partialInfo = nil
    if (self._sendTotal or 0) > 1 and (self._sendSuccessCount or 0) > 0 then
        partialInfo = {
            failedPart = (self._sendDone or 0) + 1,
            totalParts = self._sendTotal,
            delivered = self._sendSuccessCount,
        }
    end
    self._currentSendItem = nil
    self._sendDone = self._sendDone + 1
    self._sendFailCount = self._sendFailCount + 1
    self:NotifySendError(target, reason, partialInfo, reportInfo)
    self:DispatchNextQueuedMail()
end

function MailTransport:ParseQuestMailBody(body)
    return Addon.MailInbox:ParseQuestMailBody(body)
end

function MailTransport:IsQuestMailSubject(subject)
    return Addon.MailInbox:IsQuestMailSubject(subject)
end

function MailTransport:IsCoopMailSubject(subject)
    return Addon.MailInbox:IsCoopMailSubject(subject)
end

function MailTransport:ParseQuestPartMailBody(body)
    return Addon.MailInbox:ParseQuestPartMailBody(body)
end

function MailTransport:IsCompletionMailSubject(subject)
    return Addon.MailInbox:IsCompletionMailSubject(subject)
end

function MailTransport:ParseCompletionMailBody(body)
    return Addon.MailInbox:ParseCompletionMailBody(body)
end

function MailTransport:ProcessCompletionMail(mailId, senderDisplayName, subject, body)
    return Addon.MailInbox:ProcessCompletionMail(mailId, senderDisplayName, subject, body)
end

function MailTransport:IngestReceivedMail(mailId)
    return Addon.MailInbox:IngestReceivedMail(mailId)
end

function MailTransport:ScanInbox(requestOpen)
    return Addon.MailInbox:ScanInbox(requestOpen)
end

function MailTransport:OnMailReadable(mailId)
    return Addon.MailInbox:OnMailReadable(mailId)
end

function MailTransport:OnMailRemoved(mailId)
    return Addon.MailInbox:OnMailRemoved(mailId)
end

function MailTransport:GetReceivedMailCount()
    return Addon.MailInbox:GetReceivedMailCount()
end

function MailTransport:IsProfileMailSubject(subject)
    return Addon.MailInbox:IsProfileMailSubject(subject)
end

function MailTransport:ParseProfileMailBody(body)
    return Addon.MailInbox:ParseProfileMailBody(body)
end

function MailTransport:ProcessProfileMail(mailId, senderDisplayName, subject, body)
    return Addon.MailInbox:ProcessProfileMail(mailId, senderDisplayName, subject, body)
end
