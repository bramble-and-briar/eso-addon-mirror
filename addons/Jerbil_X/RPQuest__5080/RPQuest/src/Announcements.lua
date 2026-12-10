-- Ref: docs/adr/0003-integracion-nativa-ui-diario-mapa-y-hud.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0021-visor-pergamino-lore-reader-y-esquema-v8.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.Announcements = {}
local Announcements = Addon.Announcements

function Announcements:ShowAlert(message, isError)
    if not message or message == "" then return end

    local category = isError and UI_ALERT_CATEGORY_ERROR or UI_ALERT_CATEGORY_ALERT
    local soundId = isError and SOUNDS.GENERAL_ALERT_ERROR or SOUNDS.QUEST_OBJECTIVE_INCREMENT
    ZO_Alert(category, soundId, message)
end

local function emitSmallBanner(text, soundId)
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_SMALL_TEXT, soundId)
    params:SetText(text)
    params:SetCSAType(CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_CONDITION_COMPLETED)
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
end

function Announcements:AnnounceQuestProgress(quest, matchedTarget)
    if not quest then return end

    local fallbackTarget = quest.targets and quest.targets[1]
    local target = matchedTarget or fallbackTarget
    local tName = (target and target.name) or ""
    local tCur = (target and target.currentCount) or 0
    local tReq = (target and target.requiredCount) or 1

    local text = Addon.Locale:Get("CSA_QUEST_PROGRESS", tName, tCur, tReq)
    emitSmallBanner(text, SOUNDS.QUEST_OBJECTIVE_INCREMENT)
end

function Announcements:AnnounceDialogueProgress(quest, dialogue)
    if not quest then return end

    local customMsg = dialogue and dialogue.announcementMessage
    if type(customMsg) == "string" then
        local trimmed = customMsg:gsub("^%s+", ""):gsub("%s+$", "")
        if trimmed == "" then
            PlaySound(SOUNDS.QUEST_OBJECTIVE_INCREMENT)
            return
        end
        emitSmallBanner(trimmed, SOUNDS.QUEST_OBJECTIVE_INCREMENT)
        return
    end

    local npcName = (dialogue and dialogue.npcName) or ""
    local text = Addon.Locale:Get("CSA_DIALOGUE_PROGRESS", npcName)
    emitSmallBanner(text, SOUNDS.QUEST_OBJECTIVE_INCREMENT)
end

local function emitLargeBanner(mainText, subText, soundId, csaType)
    local params = CENTER_SCREEN_ANNOUNCE:CreateMessageParams(CSA_CATEGORY_LARGE_TEXT, soundId)
    params:SetText(mainText, subText)
    if csaType then
        params:SetCSAType(csaType)
    end
    CENTER_SCREEN_ANNOUNCE:AddMessageWithParams(params)
end

local function stripEsoColorTags(text)
    if type(text) ~= "string" then
        return ""
    end
    return (text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", ""))
end

local function buildParchmentObjectivesSection(quest)
    local lines = {}
    local targets = type(quest.targets) == "table" and quest.targets or {}
    for _, t in ipairs(targets) do
        local currentCount = t.currentCount or 0
        local requiredCount = t.requiredCount or 1
        local isCompleted = (currentCount >= requiredCount)
        local formatKey = (t.isPlayer == true) and "OBJECTIVE_DUEL_FORMAT" or "OBJECTIVE_KILL_FORMAT"
        local prefix = isCompleted and "[X] " or "[ ] "
        local line = Addon.Locale:Get(formatKey, t.name or "", currentCount, requiredCount):gsub("^•%s*", prefix)
        if t.optional == true then
            line = line .. stripEsoColorTags(Addon.Locale:Get("OBJECTIVE_OPTIONAL_SUFFIX"))
        end
        table.insert(lines, line)
    end

    local discoveries = type(quest.discoveries) == "table" and quest.discoveries or {}
    for i, d in ipairs(discoveries) do
        if type(d) == "table" then
            if d.discovered == true then
                local clueLine = Addon.Locale:Get("DISCOVERY_CLUE_FORMAT", d.message or ""):gsub("^•%s*", "[X] ")
                table.insert(lines, clueLine)
            elseif d.required == true then
                table.insert(lines, "[ ] " .. Addon.Locale:Get("MAP_TOOLTIP_DISCOVERY_PLAYER", i))
            end
        end
    end

    local dialogues = type(quest.dialogues) == "table" and quest.dialogues or {}
    for _, dlg in ipairs(dialogues) do
        if type(dlg) == "table" and dlg.required == true then
            local isSpoken = (dlg.executed == true or dlg.spoken == true)
            local prefix = isSpoken and "[X] " or "[ ] "
            local npcName = type(dlg.npcName) == "string" and stripEsoColorTags(dlg.npcName) or ""
            table.insert(lines, prefix .. Addon.Locale:Get("OBJECTIVE_DIALOGUE_FORMAT", npcName))
        end
    end

    if #lines == 0 then
        return nil
    end

    return table.concat(lines, "\n\n")
end

local function getDialogueSourceLabel(dlg)
    local localeKey = Addon.QuestRuntime:GetDialogueSourceLocaleKey(dlg)
    return stripEsoColorTags(Addon.Locale:Get(localeKey))
end

local function buildParchmentDialoguesSection(quest)
    local dialogues = type(quest.dialogues) == "table" and quest.dialogues or {}
    local lines = {}
    for _, dlg in ipairs(dialogues) do
        if type(dlg) == "table" and (dlg.executed == true or dlg.spoken == true) then
            local npcName = type(dlg.npcName) == "string" and dlg.npcName or ""
            local rawLine = (dlg.vampireAltUnlocked == true and type(dlg.vampireAltText) == "string" and dlg.vampireAltText ~= "")
                and dlg.vampireAltText
                or (type(dlg.response) == "string" and dlg.response or dlg.text)
            local response = type(rawLine) == "string"
                and stripEsoColorTags(rawLine):gsub("^%s+", ""):gsub("%s+$", "")
                or ""
            local sourceLabel = getDialogueSourceLabel(dlg)
            if response ~= "" then
                table.insert(lines, "[" .. sourceLabel .. "] " .. stripEsoColorTags(npcName) .. ": " .. response)
            else
                table.insert(lines, "[" .. sourceLabel .. "] " .. stripEsoColorTags(Addon.Locale:Get("DIALOGUE_SPOKEN_FORMAT", npcName)))
            end
        end
    end

    if #lines == 0 then
        return nil
    end

    return Addon.Locale:Get("LABEL_SPOKEN_DIALOGUES_HEADER") .. "\n\n" .. table.concat(lines, "\n\n")
end

local function buildParchmentCompletionSection(quest)
    local resolution = Addon.QuestRepository and Addon.QuestRepository.GetQuestResolution and Addon.QuestRepository:GetQuestResolution(quest) or quest.resolution
    local isCompleted = (resolution == "completed")
        or (quest.completed == true and resolution ~= "failed" and resolution ~= "rejected" and not quest.failed)
    if not isCompleted then
        return nil
    end

    local completionMsg = type(quest.completionMessage) == "string"
        and stripEsoColorTags(quest.completionMessage):gsub("^%s+", ""):gsub("%s+$", "")
        or ""
    if completionMsg == "" then
        return nil
    end

    return Addon.Locale:Get("LABEL_COMPLETION_MESSAGE_HEADER") .. "\n\n" .. completionMsg
end

local function buildParchmentMetaSection(quest)
    local lines = {}
    local fromName = (type(quest.senderCharacterName) == "string" and quest.senderCharacterName ~= "")
        and stripEsoColorTags(quest.senderCharacterName)
        or ((type(quest.senderDisplayName) == "string" and quest.senderDisplayName ~= "")
            and stripEsoColorTags(quest.senderDisplayName)
            or nil)
    if fromName then
        table.insert(lines, stripEsoColorTags(Addon.Locale:Get("MAIL_FROM_LABEL", fromName)))
    end

    local locText = (type(quest.mapName) == "string" and quest.mapName ~= "")
        and stripEsoColorTags(quest.mapName)
        or nil
    if locText then
        table.insert(lines, stripEsoColorTags(Addon.Locale:Get("LABEL_LOCATION", locText)))
    end

    if #lines == 0 then
        return nil
    end
    return table.concat(lines, "\n")
end

local function buildParchmentProgressSection(quest, separator)
    local sections = {}
    local metaSection = buildParchmentMetaSection(quest)
    if metaSection then
        table.insert(sections, metaSection)
    end
    local objectivesSection = buildParchmentObjectivesSection(quest)
    if objectivesSection then
        table.insert(sections, objectivesSection)
    end
    local dialoguesSection = buildParchmentDialoguesSection(quest)
    if dialoguesSection then
        table.insert(sections, dialoguesSection)
    end
    local completionSection = buildParchmentCompletionSection(quest)
    if completionSection then
        table.insert(sections, completionSection)
    end
    if #sections == 0 then
        return nil
    end
    local joiner = (type(separator) == "string" and separator ~= "")
        and ("\n\n" .. separator .. "\n\n")
        or "\n\n"
    return table.concat(sections, joiner)
end

function Announcements:ShowQuestParchment(quest, options)
    if type(quest) ~= "table" or quest.parchmentEnabled ~= true then
        return false
    end
    local autoOpen = (type(options) == "table" and options.autoOpen == true)
    if autoOpen then
        if IsUnitInCombat("player") or IsInteracting() or ZO_Dialogs_IsShowingDialog() then
            return false
        end
    end

    local medium = (Addon.QuestDraftStore and Addon.QuestDraftStore.GetParchmentMediumConstant)
        and Addon.QuestDraftStore:GetParchmentMediumConstant(quest.parchmentMedium)
        or BOOK_MEDIUM_SCROLL
    local _, _, pageWidth = GetBookMediumInfo(medium)
    local dividerWidth = (type(pageWidth) == "number" and pageWidth > 0) and math.floor(pageWidth) or 400
    local separator = string.format("|t%d:4:%s|t", dividerWidth, Addon.Constants.UI.DIVIDER_TEXTURE)

    local title = (type(quest.title) == "string") and quest.title or ""
    local body = (type(quest.description) == "string") and quest.description or ""
    local progressSection = buildParchmentProgressSection(quest, separator)
    if progressSection then
        if body ~= "" then
            body = body .. "\n\n" .. separator .. "\n\n" .. progressSection
        else
            body = progressSection
        end
    end
    LORE_READER:Show(title, body, medium, true)
    return true
end

local function showEntityParchment(quest, entity, fallbackTitle, options)
    if type(entity) ~= "table" or entity.parchmentEnabled ~= true then
        return false
    end
    local autoOpen = (type(options) == "table" and options.autoOpen == true)
    local allowDuringInteraction = (type(options) == "table" and options.allowDuringInteraction == true)
    if autoOpen then
        if IsUnitInCombat("player") or ZO_Dialogs_IsShowingDialog() or (not allowDuringInteraction and IsInteracting()) then
            return false
        end
    end

    local title = (type(entity.parchmentTitle) == "string" and entity.parchmentTitle ~= "")
        and entity.parchmentTitle
        or ((type(fallbackTitle) == "string" and fallbackTitle ~= "") and fallbackTitle
            or (type(quest) == "table" and type(quest.title) == "string" and quest.title or ""))
    local body = (type(entity.parchmentBody) == "string") and entity.parchmentBody or ""
    local medium = (Addon.QuestDraftStore and Addon.QuestDraftStore.GetParchmentMediumConstant)
        and Addon.QuestDraftStore:GetParchmentMediumConstant(entity.parchmentMedium)
        or BOOK_MEDIUM_SCROLL
    LORE_READER:Show(title, body, medium, true)
    return true
end

function Announcements:ShowDialogueParchment(quest, dialogue, options)
    return showEntityParchment(quest, dialogue, type(dialogue) == "table" and dialogue.npcName or nil, options)
end

function Announcements:ShowDiscoveryParchment(quest, point, options)
    return showEntityParchment(quest, point, type(point) == "table" and point.message or nil, options)
end

local LORE_READER_SCENES = {
    "loreReaderDefault",
    "loreReaderCustomKeyboard",
    "gamepad_loreReaderDefault",
    "loreReaderCustomGamepad",
}

local LORE_READER_SCENE_LOOKUP = {
    loreReaderDefault = true,
    loreReaderCustomKeyboard = true,
    gamepad_loreReaderDefault = true,
    loreReaderCustomGamepad = true,
}

local function isLoreReaderShowing()
    for _, sceneName in ipairs(LORE_READER_SCENES) do
        if SCENE_MANAGER:IsShowing(sceneName) then
            return true
        end
    end
    return false
end

local function hideLoreReader()
    for _, sceneName in ipairs(LORE_READER_SCENES) do
        if SCENE_MANAGER:IsShowing(sceneName) then
            SCENE_MANAGER:Hide(sceneName)
        end
    end
end

Announcements._parchmentCycle = Announcements._parchmentCycle or {
    questId = nil,
    index = 0,
    openedFromJournal = false,
}

function Announcements:ResetParchmentCycle()
    self._parchmentCycle.questId = nil
    self._parchmentCycle.index = 0
    self._parchmentCycle.openedFromJournal = false
end

local function ensureLoreReaderSceneHook(self)
    if self._loreReaderHooked then
        return
    end
    self._loreReaderHooked = true
    SCENE_MANAGER:RegisterCallback("SceneStateChange", function(scene, _oldState, newState)
        if newState ~= SCENE_HIDDEN or not scene then
            return
        end
        local sceneName = scene.GetName and scene:GetName() or nil
        if sceneName and LORE_READER_SCENE_LOOKUP[sceneName] and not isLoreReaderShowing() then
            self:ResetParchmentCycle()
        end
    end)
end

local function resolveCycleTargetQuest(self, isOpen)
    local repo = Addon.QuestRepository
    if not repo then
        return nil, false
    end

    local selectedId = Addon.JournalTab and Addon.JournalTab.selectedQuestId
    if SCENE_MANAGER:IsShowing("questJournal") and selectedId then
        local selected = repo:GetQuestById(selectedId)
        if selected then
            return selected, true
        end
    end

    if isOpen and self._parchmentCycle.openedFromJournal and self._parchmentCycle.questId ~= nil then
        local cycleQuest = repo:GetQuestById(self._parchmentCycle.questId)
        if cycleQuest then
            return cycleQuest, true
        end
    end

    local activeQuest = repo:GetActiveQuest()
    if activeQuest then
        return activeQuest, false
    end

    if selectedId then
        local selected = repo:GetQuestById(selectedId)
        if selected then
            return selected, false
        end
    end

    return nil, false
end

function Announcements:GetAvailableParchments(quest)
    local items = {}
    if type(quest) ~= "table" then
        return items
    end
    if quest.parchmentEnabled == true then
        table.insert(items, { kind = "quest", quest = quest })
    end
    if type(quest.discoveries) == "table" then
        for _, point in ipairs(quest.discoveries) do
            if type(point) == "table" and point.parchmentEnabled == true and point.parchmentUnlocked == true then
                table.insert(items, { kind = "discovery", quest = quest, discovery = point })
            end
        end
    end
    if type(quest.dialogues) == "table" then
        for _, dlg in ipairs(quest.dialogues) do
            if type(dlg) == "table" then
                if dlg.parchmentEnabled == true and dlg.parchmentUnlocked == true then
                    table.insert(items, { kind = "dialogue", quest = quest, dialogue = dlg })
                end
            end
        end
    end
    return items
end

function Announcements:CycleQuestParchments()
    ensureLoreReaderSceneHook(self)

    local loreOpen = isLoreReaderShowing()
    if not loreOpen then
        self:ResetParchmentCycle()
    end

    local quest, openedFromJournal = resolveCycleTargetQuest(self, loreOpen)
    local parchments = self:GetAvailableParchments(quest)
    if #parchments == 0 then
        self:ResetParchmentCycle()
        return false
    end

    local cycle = self._parchmentCycle
    if not loreOpen or cycle.index == 0 or cycle.questId ~= quest.id then
        cycle.questId = quest.id
        cycle.index = 1
        cycle.openedFromJournal = openedFromJournal
    else
        local nextIndex = cycle.index + 1
        if nextIndex > #parchments then
            hideLoreReader()
            self:ResetParchmentCycle()
            return true
        end
        cycle.index = nextIndex
    end

    local entry = parchments[cycle.index]
    if entry.kind == "quest" then
        return self:ShowQuestParchment(entry.quest, { autoOpen = false })
    elseif entry.kind == "discovery" then
        return self:ShowDiscoveryParchment(entry.quest, entry.discovery, { autoOpen = false })
    end
    return self:ShowDialogueParchment(entry.quest, entry.dialogue, { autoOpen = false })
end

function Announcements:AnnounceQuestAccepted(quest)
    if not quest then return end

    local questTitle = quest.title or ""
    local mainText = zo_strformat(SI_NOTIFYTEXT_QUEST_ACCEPT, questTitle)
    emitLargeBanner(mainText, nil, SOUNDS.QUEST_ACCEPTED, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED)
    self:ShowQuestParchment(quest, { autoOpen = true })
end

function Announcements:AnnounceQuestReceived(quest)
    if not quest then return end

    local mainText = Addon.Locale:Get("CSA_QUEST_RECEIVED")
    local subText = (type(quest.title) == "string" and quest.title ~= "") and quest.title or nil
    local soundId = SOUNDS.QUEST_OBJECTIVE_INCREMENT or SOUNDS.BOOK_PAGE_TURN
    emitLargeBanner(mainText, subText, soundId, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_ADDED)
    self:ShowQuestParchment(quest, { autoOpen = true })
end

function Announcements:AnnounceQuestCompleted(quest, _matchedTarget)
    if not quest then return end

    local mainText = Addon.Locale:Get("CSA_QUEST_COMPLETED", quest.title or "")
    local customMsg = type(quest.completionMessage) == "string"
        and quest.completionMessage:gsub("^%s+", ""):gsub("%s+$", "")
        or ""
    local subText = (customMsg ~= "") and customMsg or nil

    emitLargeBanner(mainText, subText, SOUNDS.QUEST_COMPLETED, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_COMPLETED)
end

local function emitDiscoveryStyleMessage(text)
    local soundId = SOUNDS.QUEST_OBJECTIVE_INCREMENT or SOUNDS.BOOK_PAGE_TURN
    emitSmallBanner(text, soundId)
    CHAT_SYSTEM:AddMessage(Addon.Constants.UI.CHAT_PREFIX .. text)
end

function Announcements:AnnounceDiscovery(_quest, point)
    if not point or type(point.message) ~= "string" or point.message == "" then
        return
    end
    emitDiscoveryStyleMessage(point.message)
end

function Announcements:AnnounceDialogueVampireFeed(_quest, dialogue)
    if type(dialogue) ~= "table" then
        return
    end
    local rawText = type(dialogue.vampireAltText) == "string" and dialogue.vampireAltText or ""
    local text = rawText:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" and type(dialogue.response) == "string" then
        text = dialogue.response:gsub("^%s+", ""):gsub("%s+$", "")
    end
    if text == "" then
        return
    end
    emitDiscoveryStyleMessage(text)
end

function Announcements:AnnounceTargetCustomMessage(_quest, target, overrideText)
    local rawText = (type(overrideText) == "string" and overrideText ~= "")
        and overrideText
        or (target and target.customMessage)
    if type(rawText) ~= "string" then
        return
    end
    local text = rawText:gsub("^%s+", ""):gsub("%s+$", "")
    if text == "" then return end
    emitDiscoveryStyleMessage(text)
end

function Announcements:AnnounceQuestFailed(quest, target, reasonText)
    if not quest then return end

    local mainText = Addon.Locale:Get("CSA_QUEST_FAILED", quest.title or "")
    local subText = nil
    if type(reasonText) == "string" and reasonText ~= "" then
        subText = reasonText
    elseif target and target.name and target.name ~= "" then
        subText = Addon.Locale:Get("ALERT_QUEST_FAILED_LOCATION", target.name)
    end
    local soundId = SOUNDS.QUEST_STEP_FAILED or SOUNDS.GENERAL_ALERT_ERROR

    emitLargeBanner(mainText, subText, soundId, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED)

    local chatText = subText and (mainText .. " — " .. subText) or mainText
    CHAT_SYSTEM:AddMessage(Addon.Constants.UI.CHAT_PREFIX .. "|cFF4444" .. chatText .. "|r")
end

function Announcements:AnnounceMailDecodeError(message, senderDisplayName)
    if type(message) ~= "string" or message == "" then return end

    local mainText = Addon.Locale:Get("CSA_MAIL_DECODE_ERROR")
    local hasSender = type(senderDisplayName) == "string" and senderDisplayName ~= ""
    local subText = hasSender
        and Addon.Locale:Get("ALERT_MAIL_DECODE_ERROR_FROM", senderDisplayName, message)
        or message

    emitLargeBanner(mainText, subText, SOUNDS.GENERAL_ALERT_ERROR, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED)

    local chatText = mainText .. " — " .. subText
    CHAT_SYSTEM:AddMessage(Addon.Constants.UI.CHAT_PREFIX .. "|cFF4444" .. chatText .. "|r")
end

function Announcements:AnnounceVampireInteractRefusal(variant)
    local mainText = Addon.Locale:Get("CSA_VAMPIRE_REFUSAL_TITLE")
    local subKey = "CSA_VAMPIRE_REFUSAL_SUBTITLE"
    if variant == "mesmerize" then
        subKey = "CSA_VAMPIRE_REFUSAL_MESMERIZE"
    elseif variant == "feed" then
        subKey = "CSA_VAMPIRE_REFUSAL_FEED"
    end
    local subText = Addon.Locale:Get(subKey)
    local soundId = SOUNDS.GENERAL_ALERT_ERROR or SOUNDS.QUEST_STEP_FAILED
    emitLargeBanner(mainText, subText, soundId, CENTER_SCREEN_ANNOUNCE_TYPE_QUEST_PROGRESSION_CHANGED)
end

local COOP_COUNTDOWN_CONTROL_NAME = "RPQuestCoopTetherCountdown"

local function ensureCoopTetherCountdownControl(self)
    if self._coopCountdownControl then
        return self._coopCountdownControl
    end

    local ctrl = WINDOW_MANAGER:CreateControl(COOP_COUNTDOWN_CONTROL_NAME, GuiRoot, CT_TOPLEVELCONTROL)
    ctrl:SetDimensions(440, 42)
    ctrl:SetAnchor(TOP, GuiRoot, TOP, 0, 118)
    ctrl:SetMouseEnabled(false)
    ctrl:SetHidden(true)

    local bg = WINDOW_MANAGER:CreateControl(COOP_COUNTDOWN_CONTROL_NAME .. "_Bg", ctrl, CT_BACKDROP)
    bg:SetDimensions(440, 42)
    bg:SetAnchor(TOPLEFT, ctrl, TOPLEFT, 0, 0)
    bg:SetMouseEnabled(false)
    bg:SetCenterColor(0.10, 0.03, 0.03, 0.84)
    bg:SetEdgeColor(0.88, 0.34, 0.24, 0.90)

    local label = WINDOW_MANAGER:CreateControl(COOP_COUNTDOWN_CONTROL_NAME .. "_Label", ctrl, CT_LABEL)
    label:SetDimensions(420, 34)
    label:SetAnchor(CENTER, ctrl, CENTER, 0, 0)
    label:SetFont("ZoFontWinH3")
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1.0, 0.86, 0.55, 1.0)

    self._coopCountdownControl = ctrl
    self._coopCountdownBg = bg
    self._coopCountdownLabel = label
    return ctrl
end

function Announcements:ShowCoopTetherCountdown(partnerLabel, remainingSeconds)
    local secs = math.max(1, math.ceil(tonumber(remainingSeconds) or 1))
    local who = (type(partnerLabel) == "string" and partnerLabel ~= "") and partnerLabel or "?"
    local ctrl = ensureCoopTetherCountdownControl(self)
    local text = Addon.Locale:Get("HUD_COOP_TETHER_COUNTDOWN", who, secs)
    self._coopCountdownLabel:SetText(text)
    if secs <= 5 then
        self._coopCountdownLabel:SetColor(1.0, 0.42, 0.35, 1.0)
    else
        self._coopCountdownLabel:SetColor(1.0, 0.86, 0.55, 1.0)
    end
    ctrl:SetHidden(false)
    return text
end

function Announcements:HideCoopTetherCountdown()
    if not self._coopCountdownControl then
        return
    end
    if self._coopCountdownLabel then
        self._coopCountdownLabel:SetText("")
    end
    self._coopCountdownControl:SetHidden(true)
end

function Announcements:IsCoopTetherCountdownVisible()
    return self._coopCountdownControl ~= nil and not self._coopCountdownControl:IsHidden()
end

function Announcements:GetCoopTetherCountdownText()
    if not self:IsCoopTetherCountdownVisible() or not self._coopCountdownLabel then
        return ""
    end
    return self._coopCountdownLabel:GetText() or ""
end
