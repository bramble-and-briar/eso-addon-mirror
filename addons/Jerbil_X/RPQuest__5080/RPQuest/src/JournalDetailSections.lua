-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.JournalDetailSections = {}
local DetailSections = Addon.JournalDetailSections

local function IsQuestMapOptionEnabled(quest, key)
    if not quest then return false end
    if quest[key] ~= nil then
        return quest[key] == true
    end
    return Addon.QuestRepository and Addon.QuestRepository:GetSetting(key) == true
end

local function EstimateWrappedTextHeight(text)
    local totalLines = 0
    for line in (text .. "\n"):gmatch("(.-)\n") do
        local len = #line
        totalLines = totalLines + math.max(1, math.ceil(len / 55))
    end
    return math.max(24, totalLines * 24)
end

local function FormatPreparedStatusText(quest)
    local lifecycle = Addon.QuestRepository:GetQuestLifecycle(quest)
    local resolution, pInfo = Addon.QuestRepository:GetQuestResolution(quest)
    local recLabel = (type(quest.recipientAccount) == "string" and quest.recipientAccount ~= "")
        and quest.recipientAccount
        or Addon.Locale:Get("LABEL_NO_RECIPIENT")

    if lifecycle == Addon.Constants.QUEST_LIFECYCLE.DRAFT then
        return Addon.Locale:Get("PREPARED_STATUS_DRAFT", recLabel)
    elseif resolution == "completed" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        local actorLabel = who .. charPart
        if type(pInfo.coopPartnerNames) == "table" and #pInfo.coopPartnerNames > 0 then
            actorLabel = Addon.Locale:Get("COOP_ATTRIBUTION_FORMAT", actorLabel, table.concat(pInfo.coopPartnerNames, ", "))
        end
        local stealthPart = ""
        if pInfo.wasDetected == false then
            stealthPart = " " .. Addon.Locale:Get("VALIDATE_STEALTH_UNDETECTED")
        elseif pInfo.wasDetected == true then
            stealthPart = " " .. Addon.Locale:Get("VALIDATE_STEALTH_DETECTED")
        end
        local optionalPart = ""
        if type(pInfo.optionalTargets) == "table" and #pInfo.optionalTargets > 0 then
            local optNames = {}
            for _, t in ipairs(quest.targets or {}) do
                if t.optional == true then
                    table.insert(optNames, t.name or "")
                end
            end
            local doneNames = {}
            local totalOpt = #pInfo.optionalTargets
            for i = 1, totalOpt do
                if pInfo.optionalTargets[i] == true then
                    table.insert(doneNames, optNames[i] or tostring(i))
                end
            end
            if #doneNames > 0 then
                optionalPart = Addon.Locale:Get("VALIDATE_OPTIONAL_COMPLETED", #doneNames, totalOpt, table.concat(doneNames, ", "))
            else
                optionalPart = Addon.Locale:Get("VALIDATE_OPTIONAL_NONE", totalOpt)
            end
        end
        return Addon.Locale:Get("PREPARED_STATUS_COMPLETED", actorLabel .. stealthPart .. optionalPart)
    elseif resolution == "failed" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        local actorLabel = who .. charPart
        if type(pInfo.coopPartnerNames) == "table" and #pInfo.coopPartnerNames > 0 then
            actorLabel = Addon.Locale:Get("COOP_ATTRIBUTION_FORMAT", actorLabel, table.concat(pInfo.coopPartnerNames, ", "))
        end
        local stealthPart = (pInfo.wasDetected == true) and (" " .. Addon.Locale:Get("VALIDATE_STEALTH_DETECTED")) or ""
        return Addon.Locale:Get("PREPARED_STATUS_FAILED", actorLabel .. stealthPart)
    elseif resolution == "accepted" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        return Addon.Locale:Get("PREPARED_STATUS_ACCEPTED", who .. charPart)
    elseif resolution == "rejected" and type(pInfo) == "table" then
        local who = (pInfo.senderDisplayName and pInfo.senderDisplayName ~= "") and pInfo.senderDisplayName or recLabel
        local charPart = (pInfo.characterName and pInfo.characterName ~= "") and (" (" .. pInfo.characterName .. ")") or ""
        return Addon.Locale:Get("PREPARED_STATUS_REJECTED", who .. charPart)
    end
    return Addon.Locale:Get("PREPARED_STATUS_SENT", (pInfo and pInfo.recipient) or recLabel)
end

function DetailSections.ApplyDetailStatusAndActivateLabel(tab, selectedQuest, isOffered, isPrepared, isCurrentActive)
    local isShowcase = (selectedQuest.isTutorial == true)
    local activateLabel = (isPrepared and not isShowcase) and Addon.Locale:Get("BTN_TEST_QUEST") or Addon.Locale:Get("BTN_ACTIVATE")
    local deactivateLabel = (isPrepared and not isShowcase) and Addon.Locale:Get("BTN_STOP_TEST") or Addon.Locale:Get("BTN_DEACTIVATE")

    if isOffered then
        tab.detailStatus:SetText(Addon.Locale:Get("STATUS_PENDING"))
    elseif isPrepared and selectedQuest.needsMigration then
        local statusText = Addon.Locale:Get("STATUS_NEEDS_MIGRATION")
        if type(selectedQuest.migrationReason) == "string" and selectedQuest.migrationReason ~= "" then
            statusText = statusText .. "\n|cC5C29E" .. selectedQuest.migrationReason .. "|r"
        end
        tab.detailStatus:SetText(statusText)
    elseif isPrepared and not isShowcase then
        tab.detailStatus:SetText(FormatPreparedStatusText(selectedQuest))
        tab.btnActivate:SetText(isCurrentActive and deactivateLabel or activateLabel)
    else
        local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
        if not isShowcase and resolution == nil then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_PENDING"))
        elseif resolution == "failed" or selectedQuest.failed then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_FAILED"))
            tab.btnActivate:SetText(activateLabel)
        elseif isCurrentActive then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_ACTIVE"))
            tab.btnActivate:SetText(deactivateLabel)
        elseif resolution == "completed" or selectedQuest.completed then
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_COMPLETED"))
            tab.btnActivate:SetText(activateLabel)
        else
            tab.detailStatus:SetText(Addon.Locale:Get("STATUS_AVAILABLE"))
            tab.btnActivate:SetText(activateLabel)
        end
    end

    if not isPrepared and not isShowcase and Addon.MailTransport and Addon.MailTransport.HasFailedReport and Addon.MailTransport:HasFailedReport(selectedQuest) then
        tab.detailStatus:SetText((tab.detailStatus:GetText() or "") .. "\n|cFF5555" .. Addon.Locale:Get("DETAIL_REPORT_SEND_FAILED_WARNING") .. "|r")
    end

    if not isPrepared and not isShowcase and Addon.WorldProfile and Addon.WorldProfile.ValidateQuestForLocalPlayer then
        local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
        local isPendingOrActive = isOffered or isCurrentActive or (not selectedQuest.completed and not selectedQuest.failed and resolution ~= "completed" and resolution ~= "failed")
        if isPendingOrActive then
            local preflight = Addon.WorldProfile:ValidateQuestForLocalPlayer(selectedQuest)
            if preflight and preflight.status == "red" then
                tab.detailStatus:SetText((tab.detailStatus:GetText() or "") .. "\n|cFF5555" .. Addon.Locale:Get("PREFLIGHT_WARN_MISSING_DLC") .. "|r")
            elseif preflight and preflight.status == "yellow" and preflight.reason == "phasing_mismatch" then
                tab.detailStatus:SetText((tab.detailStatus:GetText() or "") .. "\n|cFFD700" .. Addon.Locale:Get("PREFLIGHT_WARN_PHASING_MISMATCH") .. "|r")
            end
        end
    end
end

local function ResolveStealthStatusKey(selectedQuest, isSentCompleted, isSentFailed, pInfo)
    local modes = Addon.Constants.STEALTH_MODE
    local stealthMode = Addon.QuestDraftStore:NormalizeStealthMode(selectedQuest.stealthMode, selectedQuest.requireUndetected)
    if stealthMode == modes.DISABLED then
        return nil
    end
    local wasDetected = selectedQuest.wasDetected
    if (isSentCompleted or isSentFailed) and pInfo and pInfo.wasDetected ~= nil then
        wasDetected = pInfo.wasDetected
    end
    if stealthMode == modes.REQUIRED then
        if (selectedQuest.failed or isSentFailed) and wasDetected then
            return "STEALTH_STATUS_REQUIRED_FAILED"
        elseif wasDetected then
            return "STEALTH_STATUS_REQUIRED_DETECTED"
        end
        return "STEALTH_STATUS_REQUIRED_UNDETECTED"
    end
    return wasDetected and "STEALTH_STATUS_OPTIONAL_DETECTED" or "STEALTH_STATUS_OPTIONAL_UNDETECTED"
end

function DetailSections.BuildMissionDetailLines(selectedQuest, bullet)
    local lines = {}
    local hideRecommended = (selectedQuest.recommendHideMapAreas == true) or (selectedQuest.hideMapArea == true)
    if hideRecommended then
        table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_MAP_MARKERS_NOT_RECOMMENDED"))
    end
    local stealthKey = ResolveStealthStatusKey(selectedQuest, false, false, nil)
    if stealthKey then
        table.insert(lines, bullet .. Addon.Locale:Get(stealthKey))
    end
    if type(selectedQuest.coopPartners) == "table" and #selectedQuest.coopPartners > 0 then
        local activeNames = {}
        local anyEncountered = false
        for _, p in ipairs(selectedQuest.coopPartners) do
            if type(p) == "table" and p.detached ~= true then
                local pName = (type(p.characterName) == "string" and p.characterName ~= "") and p.characterName or p.accountName
                if type(pName) == "string" and pName ~= "" then
                    table.insert(activeNames, pName)
                    if p.encountered ~= false then
                        anyEncountered = true
                    end
                end
            end
        end
        if #activeNames > 0 then
            local key = anyEncountered and "DETAIL_COOP_PARTNERS" or "DETAIL_COOP_PARTNERS_WAITING"
            table.insert(lines, bullet .. Addon.Locale:Get(key, table.concat(activeNames, ", ")))
        else
            table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_INDIVIDUAL"))
        end
    elseif selectedQuest.isCoopCopy == true then
        if selectedQuest.coopDetached == true then
            table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_INDIVIDUAL"))
        else
            local hostLabel = (type(selectedQuest.sharedByCharacterName) == "string" and selectedQuest.sharedByCharacterName ~= "")
                and selectedQuest.sharedByCharacterName
                or (selectedQuest.sharedByAccount or "?")
            local key = (selectedQuest.coopEncountered == true) and "DETAIL_COOP_SHARED_BY" or "DETAIL_COOP_SHARED_BY_WAITING"
            table.insert(lines, bullet .. Addon.Locale:Get(key, hostLabel))
        end
    elseif selectedQuest.allowCoop == true and not Addon.QuestRepository:IsPreparedQuest(selectedQuest) then
        table.insert(lines, bullet .. Addon.Locale:Get("DETAIL_COOP_ALLOWED"))
    end
    return lines
end

local function AppendTargetObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted)
    local targets = selectedQuest.targets or {}
    local maxVisibleObjLines = 4
    local totalTargets = #targets
    local limit = (totalTargets > maxVisibleObjLines) and (maxVisibleObjLines - 1) or totalTargets
    local optIdx = 0

    for i = 1, limit do
        local t = targets[i]
        local currentCount = t.currentCount or 0
        local requiredCount = t.requiredCount or 1
        local isTargetCompleted = (currentCount >= requiredCount)
        if isSentCompleted then
            if t.optional == true then
                optIdx = optIdx + 1
                isTargetCompleted = (type(pInfo.optionalTargets) == "table" and pInfo.optionalTargets[optIdx] == true)
            else
                isTargetCompleted = true
                currentCount = requiredCount
            end
        elseif t.optional == true then
            optIdx = optIdx + 1
        end
        if isTargetCompleted and currentCount < requiredCount then
            currentCount = requiredCount
        end

        local prefix = isTargetCompleted and "[X] " or "[ ] "
        local formatKey = (t.isPlayer == true) and "OBJECTIVE_DUEL_FORMAT" or "OBJECTIVE_KILL_FORMAT"
        local line = Addon.Locale:Get(
            formatKey,
            t.name or "",
            currentCount,
            requiredCount
        ):gsub("^•%s*", prefix)
        if t.optional == true then
            line = line .. Addon.Locale:Get("OBJECTIVE_OPTIONAL_SUFFIX")
        end
        if (not isTargetCompleted) and isMasterSummary and Addon.QuestRepository:HasTargetLocation(t) then
            local locKey = t.locationRequired and "TARGET_DETAIL_LOC_REQUIRED" or "TARGET_DETAIL_LOC_OPTIONAL"
            line = line .. Addon.Locale:Get(locKey)
        end
        objLines[i] = line
    end
    if totalTargets > maxVisibleObjLines then
        objLines[maxVisibleObjLines] = string.format("... (+%d)", totalTargets - limit)
    end
end

local function AppendExtraObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted, isSentFailed, bullet)
    local discoveries = selectedQuest.discoveries or {}
    if #discoveries > 0 then
        if isMasterSummary then
            local sumLine = Addon.Locale:Get("DISCOVERY_PREPARED_SUMMARY", #discoveries):gsub("^•%s*", bullet)
            if selectedQuest.sequentialDiscoveries == true then
                sumLine = sumLine .. Addon.Locale:Get("DISCOVERY_SEQUENTIAL_SUFFIX")
            end
            table.insert(objLines, sumLine)
        else
            for i, d in ipairs(discoveries) do
                if d.discovered then
                    local clueLine = Addon.Locale:Get("DISCOVERY_CLUE_FORMAT", d.message or ""):gsub("^•%s*", "[X] ")
                    table.insert(objLines, clueLine)
                elseif d.required == true then
                    table.insert(objLines, "[ ] " .. Addon.Locale:Get("MAP_TOOLTIP_DISCOVERY_PLAYER", i))
                end
            end
        end
    end

    local dialogues = selectedQuest.dialogues or {}
    if not isMasterSummary then
        for _, dlg in ipairs(dialogues) do
            if type(dlg) == "table" and dlg.required == true then
                local isSpoken = (dlg.executed == true or dlg.spoken == true)
                local prefix = isSpoken and "[X] " or "[ ] "
                local npcName = type(dlg.npcName) == "string" and dlg.npcName or ""
                table.insert(objLines, prefix .. Addon.Locale:Get("OBJECTIVE_DIALOGUE_FORMAT", npcName))
            end
        end
    end
    if isMasterSummary then
        local modes = Addon.Constants.STEALTH_MODE
        local stealthMode = Addon.QuestDraftStore:NormalizeStealthMode(selectedQuest.stealthMode, selectedQuest.requireUndetected)
        if stealthMode == modes.DISABLED then
            table.insert(objLines, bullet .. Addon.Locale:Get("MASTER_STEALTH_DISABLED"))
        elseif isSentCompleted or isSentFailed or (selectedQuest.failed == true) then
            local stealthKey = ResolveStealthStatusKey(selectedQuest, isSentCompleted, isSentFailed, pInfo)
            if stealthKey then
                table.insert(objLines, bullet .. Addon.Locale:Get(stealthKey))
            end
        else
            local masterStealthKey = (stealthMode == modes.REQUIRED) and "MASTER_STEALTH_REQUIRED" or "MASTER_STEALTH_OPTIONAL"
            table.insert(objLines, bullet .. Addon.Locale:Get(masterStealthKey))
        end

        if selectedQuest.clue and selectedQuest.clue ~= "" then
            local clueLine = Addon.Locale:Get("DIALOGUE_DETAIL_CLUE_FORMAT", selectedQuest.clue):gsub("^•%s*", bullet)
            table.insert(objLines, clueLine)
        end
        if #dialogues > 0 then
            local maxNpcs = (Addon.Constants and Addon.Constants.DIALOGUE and Addon.Constants.DIALOGUE.MAX_NPCS) or 4
            local dlgLine = Addon.Locale:Get("DIALOGUE_DETAIL_NPCS_FORMAT", #dialogues, maxNpcs):gsub("^•%s*", bullet)
            table.insert(objLines, dlgLine)
        end
        local hideRecommended = (selectedQuest.recommendHideMapAreas == true) or (selectedQuest.hideMapArea == true)
        local mapRecKey = hideRecommended and "MASTER_MAP_MARKERS_HIDE" or "MASTER_MAP_MARKERS_SHOW"
        local mapRecLine = Addon.Locale:Get(mapRecKey):gsub("^•%s*", bullet)
        table.insert(objLines, mapRecLine)
        if selectedQuest.allowCoop == true then
            table.insert(objLines, bullet .. Addon.Locale:Get("MASTER_COOP_ALLOWED"))
        end
    end
end

function DetailSections.BuildObjectiveLines(selectedQuest, isPrepared, isCurrentActive)
    local objLines = {}
    local bullet = "|t16:16:/esoui/art/miscellaneous/bullet.dds|t "
    local lifecycle = Addon.QuestRepository:GetQuestLifecycle(selectedQuest)
    local resolution, pInfo
    if isPrepared then
        resolution, pInfo = Addon.QuestRepository:GetQuestResolution(selectedQuest)
    end
    local isMasterSummary = isPrepared and not isCurrentActive
    local isSentCompleted = isPrepared and lifecycle == Addon.Constants.QUEST_LIFECYCLE.SENT and resolution == "completed" and type(pInfo) == "table"
    local isSentFailed = isPrepared and lifecycle == Addon.Constants.QUEST_LIFECYCLE.SENT and resolution == "failed" and type(pInfo) == "table"

    AppendTargetObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted)
    AppendExtraObjectiveLines(objLines, selectedQuest, isMasterSummary, pInfo, isSentCompleted, isSentFailed, bullet)

    local hasTargets = type(selectedQuest.targets) == "table" and #selectedQuest.targets > 0
    local hasDiscoveries = type(selectedQuest.discoveries) == "table" and #selectedQuest.discoveries > 0
    local hasDialogues = type(selectedQuest.dialogues) == "table" and #selectedQuest.dialogues > 0
    if not hasTargets and not hasDiscoveries and not hasDialogues then
        local freeformLine = Addon.Locale:Get("OBJECTIVE_FREEFORM"):gsub("^•%s*", bullet)
        table.insert(objLines, 1, freeformLine)
    end

    return objLines
end

function DetailSections.UpdateSpokenDialoguesSection(tab, selectedQuest, isMasterSummary, bullet, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailDialoguesHeader or not tab.detailDialoguesText then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local function GetDialogueSourceLabel(dlg)
        local localeKey = Addon.QuestRuntime:GetDialogueSourceLocaleKey(dlg)
        return Addon.Locale:Get(localeKey)
    end

    local spokenLines = {}
    if not isMasterSummary then
        for _, dlg in ipairs(selectedQuest.dialogues or {}) do
            if dlg.executed == true then
                local npcName = dlg.npcName or ""
                local rawLine = (dlg.vampireAltUnlocked == true and type(dlg.vampireAltText) == "string" and dlg.vampireAltText ~= "")
                    and dlg.vampireAltText
                    or dlg.response
                local response = type(rawLine) == "string"
                    and rawLine:gsub("^%s+", ""):gsub("%s+$", "")
                    or ""
                local sourceLabel = GetDialogueSourceLabel(dlg)
                if response ~= "" then
                    table.insert(spokenLines, bullet .. "|cAAAAAA[" .. sourceLabel .. "]|r |cE8D5A0" .. npcName .. ":|r " .. response)
                else
                    local spokenLine = Addon.Locale:Get("DIALOGUE_SPOKEN_FORMAT", npcName):gsub("^•%s*", "")
                    table.insert(spokenLines, bullet .. "|cAAAAAA[" .. sourceLabel .. "]|r " .. spokenLine)
                end
            end
        end
    end

    if #spokenLines == 0 then
        tab.detailDialoguesHeader:SetHidden(true)
        tab.detailDialoguesText:SetText("")
        tab.detailDialoguesText:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local isCollapsed = (tab.detailDialoguesCollapsed == true)
    local arrowTex = isCollapsed and "/esoui/art/buttons/tree_closed_up.dds" or "/esoui/art/buttons/tree_open_up.dds"
    local titleColor = isCollapsed and "|cC5C29E" or "|cFFFFFF"
    local headerText = string.format("|t22:22:%s|t %s%s|r", arrowTex, titleColor, Addon.Locale:Get("LABEL_SPOKEN_DIALOGUES_HEADER"))

    tab.detailDialoguesHeader:ClearAnchors()
    tab.detailDialoguesHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailDialoguesHeader:SetText(headerText)
    tab.detailDialoguesHeader:SetHidden(false)

    if isCollapsed then
        tab.detailDialoguesText:SetText("")
        tab.detailDialoguesText:SetHidden(true)
        return tab.detailDialoguesHeader, 0, 14, 38
    end

    local bodyText = table.concat(spokenLines, "\n\n")
    tab.detailDialoguesText:SetDimensions(495, 0)
    tab.detailDialoguesText:SetText(bodyText)
    local textHeight = tab.detailDialoguesText.GetTextHeight and tab.detailDialoguesText:GetTextHeight()
    local boxHeight = textHeight and (textHeight + 12) or EstimateWrappedTextHeight(bodyText)
    boxHeight = math.max(24, boxHeight)
    tab.detailDialoguesText:SetDimensions(495, boxHeight)
    tab.detailDialoguesText:SetHidden(false)

    return tab.detailDialoguesText, -25, 14, 38 + boxHeight
end

function DetailSections.UpdateUnlockedParchmentsSection(tab, selectedQuest, isMasterSummary, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailDlgParchmentsHeader or type(tab.detailDlgParchmentButtons) ~= "table" then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    local unlocked = {}
    if not isMasterSummary then
        for idx, point in ipairs(selectedQuest.discoveries or {}) do
            if point.parchmentEnabled == true and point.parchmentUnlocked == true then
                table.insert(unlocked, { kind = "discovery", index = idx, entity = point })
            end
        end
        for idx, dlg in ipairs(selectedQuest.dialogues or {}) do
            if dlg.parchmentEnabled == true and dlg.parchmentUnlocked == true then
                table.insert(unlocked, { kind = "dialogue", index = idx, entity = dlg })
            end
        end
    end

    for _, btn in ipairs(tab.detailDlgParchmentButtons) do
        btn._rpqDialogueIndex = nil
        btn._rpqParchmentIndex = nil
        btn._rpqParchmentKind = nil
        btn:SetHidden(true)
    end

    if #unlocked == 0 then
        tab.detailDlgParchmentsHeader:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    tab.detailDlgParchmentsHeader:ClearAnchors()
    tab.detailDlgParchmentsHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailDlgParchmentsHeader:SetHidden(false)

    local prevControl = tab.detailDlgParchmentsHeader
    for i, entry in ipairs(unlocked) do
        local btn = tab.detailDlgParchmentButtons[i]
        if not btn then break end
        local entity = entry.entity
        local fallbackName = (entry.kind == "discovery") and entity.message or entity.npcName
        local label = (type(entity.parchmentTitle) == "string" and entity.parchmentTitle ~= "")
            and entity.parchmentTitle
            or ((type(fallbackName) == "string" and fallbackName ~= "") and fallbackName or Addon.Locale:Get("BTN_READ_PARCHMENT"))
        btn._rpqParchmentKind = entry.kind
        btn._rpqParchmentIndex = entry.index
        btn._rpqDialogueIndex = (entry.kind == "dialogue") and entry.index or nil
        btn:SetText(label)
        btn:ClearAnchors()
        if i == 1 then
            btn:SetAnchor(TOPLEFT, tab.detailDlgParchmentsHeader, BOTTOMLEFT, 25, 8)
        else
            btn:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, 6)
        end
        btn:SetHidden(false)
        prevControl = btn
    end

    return prevControl, -25, 14, 38 + (#unlocked * 34)
end

function DetailSections.UpdateCompletionMessageSection(tab, selectedQuest, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14

    if not tab.detailCompletionHeader or not tab.detailCompletionText then
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end
    local resolution = Addon.QuestRepository:GetQuestResolution(selectedQuest)
    local isCompleted = (resolution == "completed")
        or (selectedQuest.completed == true and resolution ~= "failed" and resolution ~= "rejected" and not selectedQuest.failed)
    local trimmedMsg = type(selectedQuest.completionMessage) == "string"
        and selectedQuest.completionMessage:gsub("^%s+", ""):gsub("%s+$", "")
        or ""

    if not (isCompleted and trimmedMsg ~= "") then
        tab.detailCompletionHeader:SetHidden(true)
        tab.detailCompletionText:SetText("")
        tab.detailCompletionText:SetHidden(true)
        return baseAnchor, baseOffsetX, baseOffsetY, 0
    end

    tab.detailCompletionHeader:ClearAnchors()
    tab.detailCompletionHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
    tab.detailCompletionHeader:SetHidden(false)

    tab.detailCompletionText:SetDimensions(495, 0)
    tab.detailCompletionText:SetText(trimmedMsg)
    local textHeight = tab.detailCompletionText.GetTextHeight and tab.detailCompletionText:GetTextHeight()
    local boxHeight = textHeight and (textHeight + 12) or EstimateWrappedTextHeight(trimmedMsg)
    boxHeight = math.max(24, boxHeight)
    tab.detailCompletionText:SetDimensions(495, boxHeight)
    tab.detailCompletionText:SetHidden(false)

    return tab.detailCompletionText, -25, 14, 38 + boxHeight
end

function DetailSections.UpdateDetailMapControls(tab, selectedQuest, isOffered, isPrepared, isCurrentActive, anchorControl, offsetX, offsetY)
    local baseAnchor = anchorControl or tab.detailObjText
    local baseOffsetX = offsetX or -25
    local baseOffsetY = offsetY or 14
    local needsMigration = isPrepared and (selectedQuest.needsMigration == true)
    local showToggles = (not isOffered) and (not needsMigration) and ((not isPrepared) or isCurrentActive)

    local rows = {
        {
            row = tab.mapMarkerSearchRow,
            visible = showToggles and Addon.QuestRepository:HasQuestSearchAreas(selectedQuest),
            key = "showSearchAreas",
        },
        {
            row = tab.mapMarkerLocationRow,
            visible = showToggles and Addon.QuestRepository:HasQuestTargetLocation(selectedQuest),
            key = "showLocationAreas",
        },
        {
            row = tab.mapMarkerDiscoveryRow,
            visible = showToggles and Addon.QuestRepository:HasQuestDiscoveryPoints(selectedQuest),
            key = "showDiscoveryAreas",
        },
    }

    local prevControl = tab.detailMapMarkersHeader
    local visibleCount = 0
    for _, entry in ipairs(rows) do
        local row = entry.row
        if row then
            if entry.visible then
                local isOn = IsQuestMapOptionEnabled(selectedQuest, entry.key)
                row:ClearAnchors()
                if prevControl == tab.detailMapMarkersHeader then
                    row:SetAnchor(TOPLEFT, tab.detailMapMarkersHeader, BOTTOMLEFT, 25, 8)
                else
                    row:SetAnchor(TOPLEFT, prevControl, BOTTOMLEFT, 0, 6)
                end
                ZO_CheckButton_SetCheckState(row._chk, isOn)
                ZO_CheckButton_SetLabelText(row._chk, Addon.Locale:Get(isOn and "MAP_MARKER_STATE_SHOW" or "MAP_MARKER_STATE_OFF"))
                row:SetHidden(false)
                prevControl = row
                visibleCount = visibleCount + 1
            else
                row:SetHidden(true)
            end
        end
    end

    if visibleCount > 0 and tab.detailMapMarkersHeader then
        tab.detailMapMarkersHeader:ClearAnchors()
        tab.detailMapMarkersHeader:SetAnchor(TOPLEFT, baseAnchor, BOTTOMLEFT, baseOffsetX, baseOffsetY)
        tab.detailMapMarkersHeader:SetHidden(false)
        return prevControl, -25, 14, 38 + (visibleCount * 30)
    end

    if tab.detailMapMarkersHeader then
        tab.detailMapMarkersHeader:SetHidden(true)
    end
    return baseAnchor, baseOffsetX, (baseAnchor == tab.detailObjText) and 16 or baseOffsetY, 0
end
