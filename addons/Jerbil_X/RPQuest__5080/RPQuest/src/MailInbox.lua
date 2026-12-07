-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0009-transporte-correo-multiparte-rpqp.md
-- Ref: docs/adr/0011-flujo-solo-correo-1-a-1-y-eliminacion-codigos-manuales.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.MailInbox = {}
local MailInbox = Addon.MailInbox

local MAX_MAIL_PARTS = 6
local QUEST_SUBJECT_PREFIX = "[RPQuest] "
local COOP_SUBJECT_PREFIX = "[RPQuest:Coop] "
local COMPLETION_SUBJECT_PREFIX = "[RPQuest:Done] "
local REJECTION_SUBJECT_PREFIX = "[RPQuest:Rejected] "
local ACCEPTANCE_SUBJECT_PREFIX = "[RPQuest:Accepted] "
local FAILURE_SUBJECT_PREFIX = "[RPQuest:Failed] "
local PROFILE_SUBJECT_PREFIX = "[RPQuest:Profile] "

function MailInbox:Initialize()
    self._receivedMails = {}
    self._receivedById = {}
    self._partGroups = {}
    self._dismissedMailIds = {}
    self._reportedErrorMailIds = {}
    self._notifiedMailIds = {}
    self._deleteQueue = {}
    self._deleteQueuedKeys = {}
    self._deletingMailId = nil
    self.isInitialized = true
end

function MailInbox:ParseQuestMailBody(body)
    if type(body) ~= "string" or body == "" then
        return nil, ""
    end

    local sIdx, _, code = string.find(body, "(RPQ%d+:[^%s]+)")
    if not code then
        return nil, ""
    end

    local before = (sIdx > 1) and string.sub(body, 1, sIdx - 1) or ""
    local roleMessage = before:gsub("^%s+", ""):gsub("%s+$", "")
    return code, roleMessage
end

function MailInbox:IsCoopMailSubject(subject)
    if type(subject) ~= "string" then return false end
    if string.sub(subject, 1, #COOP_SUBJECT_PREFIX) == COOP_SUBJECT_PREFIX then
        return true
    end
    return string.match(subject, "^%[RPQuest:Coop %d+/%d+%] ") ~= nil
end

function MailInbox:IsQuestMailSubject(subject)
    if type(subject) ~= "string" then return false end
    if string.sub(subject, 1, #COMPLETION_SUBJECT_PREFIX) == COMPLETION_SUBJECT_PREFIX then
        return false
    end
    if self:IsCoopMailSubject(subject) then
        return true
    end
    if string.sub(subject, 1, #QUEST_SUBJECT_PREFIX) == QUEST_SUBJECT_PREFIX then
        return true
    end
    return string.match(subject, "^%[RPQuest %d+/%d+%] ") ~= nil
end

function MailInbox:ParseQuestPartMailBody(body)
    if type(body) ~= "string" or body == "" then
        return nil
    end
    local txId, partStr, totalStr, chunk = string.match(body, "^RPQP:([0-9A-Fa-f]+):(%d+)/(%d+)\n(.*)$")
    if not txId then
        return nil
    end
    local part = tonumber(partStr)
    local total = tonumber(totalStr)
    if not part or not total or part < 1 or total < 2 or part > total or total > (MAX_MAIL_PARTS * 2) then
        return nil
    end
    return txId:upper(), part, total, chunk
end

function MailInbox:IsCompletionMailSubject(subject)
    if type(subject) ~= "string" then return false end
    return string.sub(subject, 1, #COMPLETION_SUBJECT_PREFIX) == COMPLETION_SUBJECT_PREFIX
        or string.sub(subject, 1, #REJECTION_SUBJECT_PREFIX) == REJECTION_SUBJECT_PREFIX
        or string.sub(subject, 1, #ACCEPTANCE_SUBJECT_PREFIX) == ACCEPTANCE_SUBJECT_PREFIX
        or string.sub(subject, 1, #FAILURE_SUBJECT_PREFIX) == FAILURE_SUBJECT_PREFIX
end

function MailInbox:ParseCompletionMailBody(body)
    if type(body) ~= "string" or body == "" then
        return nil
    end
    local _, _, code = string.find(body, "(RPQC1:[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]:[^%s]+)")
    return code
end

function MailInbox:IsProfileMailSubject(subject)
    if type(subject) ~= "string" then return false end
    return string.sub(subject, 1, #PROFILE_SUBJECT_PREFIX) == PROFILE_SUBJECT_PREFIX
end

function MailInbox:ParseProfileMailBody(body)
    if type(body) ~= "string" or body == "" then
        return nil
    end
    local _, _, code = string.find(body, "(RPQW1:[0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f][0-9A-Fa-f]:[^%s]+)")
    return code
end

function MailInbox:IngestProfileFromBody(senderDisplayName, body)
    local rpqw1Code = self:ParseProfileMailBody(body)
    if not rpqw1Code then
        return nil
    end
    if not Addon.ShareCodec or not Addon.ShareCodec.DecodeWorldProfile then
        return nil
    end
    local decoded = Addon.ShareCodec:DecodeWorldProfile(rpqw1Code)
    if not decoded then
        return nil
    end
    if Addon.QuestRepository and Addon.QuestRepository.SaveWorldProfile then
        return Addon.QuestRepository:SaveWorldProfile(senderDisplayName, decoded)
    end
    return nil
end

function MailInbox:ProcessProfileMail(mailId, senderDisplayName, _subject, body)
    local idKey = tostring(mailId)
    if self._dismissedMailIds and self._dismissedMailIds[idKey] then
        return false
    end

    local saved = self:IngestProfileFromBody(senderDisplayName, body)
    if not saved then
        return false
    end

    self:DisposeMailIds({ mailId })
    return true
end

function MailInbox:ProcessCompletionMail(mailId, senderDisplayName, _subject, body)
    local idKey = tostring(mailId)
    if self._dismissedMailIds and self._dismissedMailIds[idKey] then
        return false
    end

    local rpqc1Code = self:ParseCompletionMailBody(body)
    if not rpqc1Code then
        return false
    end

    self:IngestProfileFromBody(senderDisplayName, body)

    local preparedQuests = Addon.QuestRepository:GetQuestsByRole(Addon.Constants.QUEST_ROLE.PREPARED)
    for _, q in ipairs(preparedQuests) do
        local ok, res = Addon.QuestRepository:ValidateResultCode(q.id, rpqc1Code)
        if ok and type(res) == "table" then
            local _, isNew = Addon.QuestRepository:RecordMailDelivery(q.id, senderDisplayName, res)
            if isNew and Addon.Announcements and Addon.Announcements.ShowAlert then
                local who = (type(senderDisplayName) == "string" and senderDisplayName ~= "")
                    and senderDisplayName
                    or (res.characterName or "")
                if type(res.coopPartnerNames) == "table" and #res.coopPartnerNames > 0 then
                    local hostLabel = (type(res.characterName) == "string" and res.characterName ~= "" and res.characterName ~= who)
                        and (who .. " (" .. res.characterName .. ")")
                        or who
                    who = Addon.Locale:Get("COOP_ATTRIBUTION_FORMAT", hostLabel, table.concat(res.coopPartnerNames, ", "))
                end
                local alertKey = "ALERT_MAIL_DELIVERY_VALIDATED"
                if res.resultType == "accepted" or res.accepted then
                    alertKey = "ALERT_MAIL_ACCEPTANCE_RECEIVED"
                elseif res.resultType == "failed" or res.failed then
                    alertKey = "ALERT_MAIL_FAILURE_RECEIVED"
                elseif res.resultType == "rejected" or res.rejected or res.completed == false then
                    alertKey = "ALERT_MAIL_REJECTION_RECEIVED"
                end
                Addon.Announcements:ShowAlert(Addon.Locale:Get(alertKey, who, q.title or ""), false)
            end
            self:DisposeMailIds({ mailId })
            return true
        end
    end
    return false
end

function MailInbox:IngestReceivedMail(mailId)
    local idKey = tostring(mailId)
    local idx = self._receivedById and self._receivedById[idKey]
    local existing = idx and self._receivedMails[idx]
    if existing and existing.isIncomplete then
        return nil, "ERR_MAIL_INCOMPLETE"
    end

    local entry = self:RemoveEntryById(mailId)
    if not entry then
        return nil, "ERR_INVALID_CODE"
    end

    local autoAccept = Addon.QuestRepository and Addon.QuestRepository:GetSetting("autoAcceptMail")
    local targetStatus = autoAccept and Addon.Constants.QUEST_STATUS.ACTIVE or Addon.Constants.QUEST_STATUS.OFFERED
    local imported, err, isDuplicate = Addon.QuestRepository:ImportQuestFromCode(entry.questCode, entry.senderDisplayName, {
        status = targetStatus,
        sourceMailId = entry.idKey,
        senderCharacterName = entry.senderCharacterName,
        isCoopCopy = (entry.isCoop == true),
    })
    if not imported and not isDuplicate then
        table.insert(self._receivedMails, entry)
        self:RebuildReceivedIndex()
        return nil, err
    end

    self:DisposeEntryMails(entry)
    self:CleanupOrphanPartGroups(entry)
    return imported, nil, entry, isDuplicate
end

function MailInbox:UpsertReceivedEntry(entry)
    local existingIdx = self._receivedById[entry.idKey]
    if existingIdx then
        self._receivedMails[existingIdx] = entry
    else
        table.insert(self._receivedMails, entry)
        self._receivedById[entry.idKey] = #self._receivedMails
    end

    if not entry.isIncomplete then
        self._notifiedMailIds = self._notifiedMailIds or {}
        if not self._notifiedMailIds[entry.idKey] then
            self._notifiedMailIds[entry.idKey] = true
            local imported, _, _, isDuplicate = self:IngestReceivedMail(entry.idKey)
            if imported and not isDuplicate then
                if Addon.QuestRepository and Addon.QuestRepository:GetSetting("autoOpenJournalOnReceive")
                    and not IsUnitInCombat("player")
                    and Addon.JournalTab then
                    Addon.JournalTab:OpenTab()
                    Addon.JournalTab:SelectQuest(imported.id)
                end
                if Addon.Announcements then
                    if Addon.QuestRepository:GetSetting("autoAcceptMail") then
                        Addon.QuestRepository:NotifyListeners("QUEST_ACCEPTED", imported)
                        if Addon.Announcements.AnnounceQuestAccepted then
                            Addon.Announcements:AnnounceQuestAccepted(imported)
                        end
                    else
                        if Addon.Announcements.AnnounceQuestReceived then
                            Addon.Announcements:AnnounceQuestReceived(imported)
                        end
                        if Addon.Announcements.ShowAlert then
                            local who = (type(entry.senderDisplayName) == "string" and entry.senderDisplayName ~= "")
                                and entry.senderDisplayName
                                or entry.senderCharacterName or ""
                            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_MAIL_QUEST_OFFERED", imported.title or entry.title or "", who), false)
                        end
                    end
                end
            end
        end
    end
end

function MailInbox:GetOrCreatePartGroup(mailId, idKey, txId, part, total, chunk, senderDisplayName, senderCharacterName, subject, secsSinceReceived)
    local normSender = Addon.QuestRepository:NormalizeAccountName(senderDisplayName)
    local isCoop = self:IsCoopMailSubject(subject)
    self._partGroups = self._partGroups or {}
    local groupKey = string.format("part:%s:%s:%d", normSender:lower(), txId, total)
    local group = self._partGroups[groupKey]
    if not group then
        group = {
            groupKey = groupKey,
            txId = txId,
            total = total,
            senderDisplayName = normSender,
            senderCharacterName = senderCharacterName or "",
            subject = subject or "",
            isCoop = isCoop,
            parts = {},
            mailIds = {},
            mailIdByKey = {},
            secsSinceReceived = secsSinceReceived or 0,
        }
        self._partGroups[groupKey] = group
    elseif isCoop then
        group.isCoop = true
    end

    group.parts[part] = chunk
    group.mailIds[part] = mailId
    group.mailIdByKey[idKey] = part
    if type(secsSinceReceived) == "number" then
        group.secsSinceReceived = math.min(group.secsSinceReceived, secsSinceReceived)
    end
    return groupKey, group
end

function MailInbox:CountReceivedParts(group)
    local receivedCount = 0
    local allMailIds = {}
    for i = 1, group.total do
        if group.parts[i] ~= nil then
            receivedCount = receivedCount + 1
        end
        if group.mailIds[i] ~= nil then
            table.insert(allMailIds, group.mailIds[i])
        end
    end
    return receivedCount, allMailIds
end

function MailInbox:FinalizeCompletePartGroup(groupKey, group, allMailIds)
    local fullBody = table.concat(group.parts, "", 1, group.total)
    local code, roleMessage = self:ParseQuestMailBody(fullBody)
    if not code then
        return false, "ERR_IMPORT_INVALID_FORMAT", groupKey
    end

    local decoded, errKey = Addon.ShareCodec:DecodeQuest(code)
    if not decoded then
        return false, errKey, groupKey
    end

    self:UpsertReceivedEntry({
        mailId = groupKey,
        idKey = groupKey,
        mailIds = allMailIds,
        senderDisplayName = group.senderDisplayName,
        senderCharacterName = group.senderCharacterName,
        subject = group.subject,
        isCoop = (group.isCoop == true),
        title = decoded.title or "",
        roleMessage = roleMessage,
        questCode = code,
        decodedQuest = decoded,
        isIncomplete = false,
        partsReceived = group.total,
        partsTotal = group.total,
        secsSinceReceived = group.secsSinceReceived,
    })
    return true
end

function MailInbox:UpsertPartMail(mailId, idKey, senderDisplayName, senderCharacterName, subject, body, secsSinceReceived)
    local txId, part, total, chunk = self:ParseQuestPartMailBody(body)
    if not txId then
        return nil
    end

    local groupKey, group = self:GetOrCreatePartGroup(
        mailId, idKey, txId, part, total, chunk,
        senderDisplayName, senderCharacterName, subject, secsSinceReceived
    )
    local receivedCount, allMailIds = self:CountReceivedParts(group)

    if receivedCount < total then
        local cleanTitle = (subject or "")
            :gsub("^%[RPQuest:Coop %d+/%d+%]%s*", "")
            :gsub("^%[RPQuest %d+/%d+%]%s*", "")
        self:UpsertReceivedEntry({
            mailId = groupKey,
            idKey = groupKey,
            mailIds = allMailIds,
            senderDisplayName = group.senderDisplayName,
            senderCharacterName = group.senderCharacterName,
            subject = group.subject,
            isCoop = (group.isCoop == true),
            title = cleanTitle,
            roleMessage = "",
            isIncomplete = true,
            partsReceived = receivedCount,
            partsTotal = total,
            secsSinceReceived = group.secsSinceReceived,
        })
        return true
    end

    return self:FinalizeCompletePartGroup(groupKey, group, allMailIds)
end

function MailInbox:UpsertReceivedMail(mailId, senderDisplayName, senderCharacterName, subject, body, secsSinceReceived)
    local idKey = tostring(mailId)
    if self._dismissedMailIds and self._dismissedMailIds[idKey] then
        return false
    end

    local partResult, partErr, partErrorKey = self:UpsertPartMail(mailId, idKey, senderDisplayName, senderCharacterName, subject, body, secsSinceReceived)
    if partResult ~= nil then
        return partResult, partErr, partErrorKey
    end

    local code, roleMessage = self:ParseQuestMailBody(body)
    if not code then
        return false, "ERR_IMPORT_INVALID_FORMAT", idKey
    end

    local decoded, errKey = Addon.ShareCodec:DecodeQuest(code)
    if not decoded then
        return false, errKey, idKey
    end

    self:UpsertReceivedEntry({
        mailId = mailId,
        idKey = idKey,
        mailIds = { mailId },
        senderDisplayName = Addon.QuestRepository:NormalizeAccountName(senderDisplayName),
        senderCharacterName = senderCharacterName or "",
        subject = subject or "",
        isCoop = self:IsCoopMailSubject(subject),
        title = decoded.title or "",
        roleMessage = roleMessage,
        questCode = code,
        decodedQuest = decoded,
        isIncomplete = false,
        partsReceived = 1,
        partsTotal = 1,
        secsSinceReceived = secsSinceReceived or 0,
    })
    return true
end

function MailInbox:RebuildReceivedIndex()
    self._receivedById = {}
    for idx, entry in ipairs(self._receivedMails) do
        self._receivedById[entry.idKey] = idx
    end
end

function MailInbox:ReportDecodeError(errorKey, errKey, senderDisplayName)
    if not errKey then return end
    self._reportedErrorMailIds = self._reportedErrorMailIds or {}
    local key = tostring(errorKey)
    if self._reportedErrorMailIds[key] then return end
    self._reportedErrorMailIds[key] = true

    local msg = Addon.Locale:Get(errKey)
    if Addon.Announcements and Addon.Announcements.ShowAlert then
        Addon.Announcements:ShowAlert(msg, true)
    end
    if Addon.Announcements and Addon.Announcements.AnnounceMailDecodeError then
        Addon.Announcements:AnnounceMailDecodeError(msg, senderDisplayName)
    end
    if Addon.MailTransport and Addon.MailTransport.NotifyListeners then
        Addon.MailTransport:NotifyListeners("MAIL_DECODE_ERROR", {
            mailId = errorKey,
            errKey = errKey,
            message = msg,
            senderDisplayName = senderDisplayName,
        })
    end
end

function MailInbox:ProcessMailItem(mailId, senderDisplayName, senderCharacterName, subject, secsSinceReceived, allowRequestRead)
    local isQuest = self:IsQuestMailSubject(subject)
    local isCompletion = (not isQuest) and self:IsCompletionMailSubject(subject)
    local isProfile = (not isQuest) and (not isCompletion) and self:IsProfileMailSubject(subject)
    if not (isQuest or isCompletion or isProfile) then return end

    local body = ReadMail(mailId) or ""
    if type(body) == "string" and body ~= "" then
        if isQuest then
            local ok, errKey, errorKey = self:UpsertReceivedMail(mailId, senderDisplayName, senderCharacterName, subject, body, secsSinceReceived)
            if not ok and errKey then
                self:ReportDecodeError(errorKey or mailId, errKey, senderDisplayName)
                self:CleanupFailedQuestMail(mailId, errorKey)
            end
        elseif isCompletion then
            self:ProcessCompletionMail(mailId, senderDisplayName, subject, body)
        else
            self:ProcessProfileMail(mailId, senderDisplayName, subject, body)
        end
    elseif allowRequestRead then
        RequestReadMail(mailId)
    end
end

function MailInbox:ScanInbox(requestOpen)
    if requestOpen and Addon.MailTransport and Addon.MailTransport.EnsureMailboxOpen then
        Addon.MailTransport:EnsureMailboxOpen()
    end

    local mailId = GetNextMailId(nil)
    while mailId ~= nil do
        local nextMailId = GetNextMailId(mailId)
        local senderDisplayName, senderCharacterName, subject, _, _, _, _, _, _, _, _, _, secsSinceReceived = GetMailItemInfo(mailId)
        self:ProcessMailItem(mailId, senderDisplayName, senderCharacterName, subject, secsSinceReceived, true)
        mailId = nextMailId
    end

    return self._receivedMails
end

function MailInbox:OnMailReadable(mailId)
    if not mailId then return end
    local senderDisplayName, senderCharacterName, subject, _, _, _, _, _, _, _, _, _, secsSinceReceived = GetMailItemInfo(mailId)
    self:ProcessMailItem(mailId, senderDisplayName, senderCharacterName, subject, secsSinceReceived, false)
end

function MailInbox:OnMailboxClosed()
    self._deleteQueue = {}
    self._deleteQueuedKeys = {}
    self._deletingMailId = nil
end

function MailInbox:OnMailRemoved(mailId)
    if not mailId then return end
    local idKey = tostring(mailId)
    if self._reportedErrorMailIds then
        self._reportedErrorMailIds[idKey] = nil
    end
    if self._notifiedMailIds then
        self._notifiedMailIds[idKey] = nil
    end
    local idx = self._receivedById and self._receivedById[idKey]
    if idx then
        table.remove(self._receivedMails, idx)
        self:RebuildReceivedIndex()
    elseif self._partGroups then
        self:RemovePartFromGroup(idKey)
    end

    if self._deleteQueuedKeys and self._deleteQueuedKeys[idKey] then
        self._deleteQueuedKeys[idKey] = nil
        if self._deleteQueue then
            for i = #self._deleteQueue, 1, -1 do
                if tostring(self._deleteQueue[i]) == idKey then
                    table.remove(self._deleteQueue, i)
                end
            end
        end
    end

    if self._deletingMailId ~= nil and tostring(self._deletingMailId) == idKey then
        self._deletingMailId = nil
        self:ProcessDeleteQueue()
    end
end

function MailInbox:RemovePartFromGroup(idKey)
    for groupKey, group in pairs(self._partGroups) do
        local part = group.mailIdByKey and group.mailIdByKey[idKey]
        if part then
            group.parts[part] = nil
            group.mailIds[part] = nil
            group.mailIdByKey[idKey] = nil
            local remaining = 0
            for i = 1, group.total do
                if group.parts[i] ~= nil then
                    remaining = remaining + 1
                end
            end
            if remaining == 0 then
                self._partGroups[groupKey] = nil
                if self._reportedErrorMailIds then
                    self._reportedErrorMailIds[groupKey] = nil
                end
                if self._notifiedMailIds then
                    self._notifiedMailIds[groupKey] = nil
                end
                self:RemoveEntryById(groupKey)
            else
                local existingIdx = self._receivedById and self._receivedById[groupKey]
                if existingIdx and self._receivedMails[existingIdx] then
                    local e = self._receivedMails[existingIdx]
                    e.isIncomplete = true
                    e.partsReceived = remaining
                    e.questCode = nil
                    e.decodedQuest = nil
                end
            end
            return
        end
    end
end

function MailInbox:GetReceivedMailCount()
    return #(self._receivedMails or {})
end

function MailInbox:RemoveEntryById(mailId)
    local idKey = tostring(mailId)
    local idx = self._receivedById and self._receivedById[idKey]
    if not idx then return nil end
    local entry = table.remove(self._receivedMails, idx)
    self:RebuildReceivedIndex()
    return entry
end

function MailInbox:ProcessDeleteQueue()
    if self._deletingMailId ~= nil then
        if GetMailItemInfo(self._deletingMailId) == nil then
            self._deletingMailId = nil
        else
            return
        end
    end

    while self._deleteQueue and #self._deleteQueue > 0 do
        local mid = table.remove(self._deleteQueue, 1)
        local idKey = tostring(mid)
        if self._deleteQueuedKeys then
            self._deleteQueuedKeys[idKey] = nil
        end
        if GetMailItemInfo(mid) ~= nil then
            self._deletingMailId = mid
            DeleteMail(mid)
            if GetMailItemInfo(mid) == nil then
                self._deletingMailId = nil
            else
                return
            end
        end
    end
end

function MailInbox:DisposeMailIds(ids)
    if type(ids) ~= "table" then return end
    local shouldDelete = Addon.QuestRepository:GetSetting("autoDeleteMail")
    if not shouldDelete then
        for _, mid in ipairs(ids) do
            self._dismissedMailIds[tostring(mid)] = true
        end
        return
    end

    self._deleteQueue = self._deleteQueue or {}
    self._deleteQueuedKeys = self._deleteQueuedKeys or {}
    for _, mid in ipairs(ids) do
        if mid ~= nil then
            local idKey = tostring(mid)
            if tostring(self._deletingMailId) ~= idKey and not self._deleteQueuedKeys[idKey] then
                self._deleteQueuedKeys[idKey] = true
                table.insert(self._deleteQueue, mid)
            end
        end
    end
    self:ProcessDeleteQueue()
end

function MailInbox:CleanupFailedQuestMail(mailId, errorKey)
    local group = errorKey and self._partGroups and self._partGroups[errorKey]
    if group then
        local ids = {}
        for _, mid in pairs(group.mailIds or {}) do
            table.insert(ids, mid)
        end
        self:DisposeMailIds(ids)
        self._partGroups[errorKey] = nil
        self:RemoveEntryById(errorKey)
        return
    end
    self:DisposeMailIds({ mailId })
end

function MailInbox:DisposeEntryMails(entry)
    local ids = (type(entry.mailIds) == "table" and #entry.mailIds > 0) and entry.mailIds or { entry.mailId }
    self:DisposeMailIds(ids)
    if self._partGroups and entry.idKey then
        self._partGroups[entry.idKey] = nil
    end
end

function MailInbox:CleanupOrphanPartGroups(entry)
    if not self._partGroups or not entry then return end
    if not (Addon.QuestRepository and Addon.QuestRepository:GetSetting("autoDeleteMail")) then
        return
    end

    local senderLower = (type(entry.senderDisplayName) == "string") and entry.senderDisplayName:lower() or ""
    if senderLower == "" then return end

    local entryTitle = (type(entry.title) == "string" and entry.title ~= "")
        and entry.title
        or ((entry.subject or "")
            :gsub("^%[RPQuest:Coop %d+/%d+%]%s*", "")
            :gsub("^%[RPQuest:Coop%]%s*", "")
            :gsub("^%[RPQuest %d+/%d+%]%s*", "")
            :gsub("^%[RPQuest%]%s*", ""))
    if entryTitle == "" then return end

    local orphanKeys = {}
    for groupKey, group in pairs(self._partGroups) do
        if groupKey ~= entry.idKey then
            local groupSenderLower = (type(group.senderDisplayName) == "string") and group.senderDisplayName:lower() or ""
            local groupTitle = (group.subject or "")
                :gsub("^%[RPQuest:Coop %d+/%d+%]%s*", "")
                :gsub("^%[RPQuest %d+/%d+%]%s*", "")
            if groupSenderLower == senderLower and groupTitle == entryTitle then
                local receivedCount = self:CountReceivedParts(group)
                if receivedCount < (group.total or 0) then
                    table.insert(orphanKeys, groupKey)
                end
            end
        end
    end

    for _, groupKey in ipairs(orphanKeys) do
        local group = self._partGroups[groupKey]
        if group then
            local ids = {}
            for _, mid in pairs(group.mailIds or {}) do
                table.insert(ids, mid)
            end
            self:DisposeMailIds(ids)
            self._partGroups[groupKey] = nil
            if self._reportedErrorMailIds then
                self._reportedErrorMailIds[groupKey] = nil
            end
            if self._notifiedMailIds then
                self._notifiedMailIds[groupKey] = nil
            end
            self:RemoveEntryById(groupKey)
        end
    end
end
