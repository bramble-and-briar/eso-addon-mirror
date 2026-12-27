-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0022-pergaminos-desbloqueables-en-dialogos-npc.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0026-flujo-ordenado-multi-mapa-y-resolucion-de-mapa-por-paso.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.DialogueInjector = {}
local DialogueInjector = Addon.DialogueInjector

local LISTENER_NAME = "RPQuest_DialogueInjector"
local VAMPIRE_WARNING_COOLDOWN_SEC = 5
local VAMPIRE_MESMERIZE_WINDOW_SEC = 120
local seenDialogues = {}
local vampireWarningCooldowns = {}
local vampireMesmerizePending = {}

local function IsUnitMesmerized(unitTag)
    if not DoesUnitExist(unitTag) then
        return false
    end
    local numBuffs = GetNumBuffs(unitTag) or 0
    for i = 1, numBuffs do
        local _, _, _, _, _, iconFilename, _, _, _, statusEffectType = GetUnitBuffInfo(unitTag, i)
        if statusEffectType == STATUS_EFFECT_TYPE_MESMERIZE then
            return true
        end
        if type(iconFilename) == "string" and iconFilename:lower():find("mesmerize", 1, true) ~= nil then
            return true
        end
    end
    return false
end

local function HasRecentMesmerizeRefusal(seenKey)
    if not seenKey then return false end
    local warnedAt = vampireMesmerizePending[seenKey]
    if not warnedAt then return false end
    local now = GetTimeStamp() or 0
    if (now - warnedAt) <= VAMPIRE_MESMERIZE_WINDOW_SEC then
        return true
    end
    vampireMesmerizePending[seenKey] = nil
    return false
end

local function GetSeenDialogueKey(match)
    if not match then return nil end
    return tostring(match.questId or 0) .. ":" .. tostring(match.npcName or ""):lower()
end

local function ApplySeenOptionColor(interaction, controlID)
    local optionControl = interaction and interaction.optionControls and interaction.optionControls[controlID]
    if not optionControl then return end
    optionControl.chosenBefore = true
    if optionControl.SetColor then
        optionControl:SetColor(GetInterfaceColor(INTERFACE_COLOR_TYPE_GENERAL, INTERFACE_GENERAL_COLOR_DISABLED))
    end
end

local function GetCurrentPlayerZoneId()
    local zoneId = GetUnitWorldPosition("player")
    if zoneId and zoneId > 0 then
        return zoneId
    end
    local zoneIndex = GetUnitZoneIndex("player")
    if zoneIndex and zoneIndex > 0 then
        return GetZoneId(zoneIndex) or 0
    end
    return 0
end

local function DisplayDialogueResponse(interaction, responseText)
    if not interaction then return end
    local text = (type(responseText) == "string" and responseText ~= "") and responseText or "..."
    if interaction.textControl and interaction.textControl.SetText then
        interaction.textControl:SetText(text)
    elseif interaction.control and interaction.control.GetNamedChild then
        local bodyLabel = interaction.control:GetNamedChild("TargetAreaBodyText")
        if bodyLabel and bodyLabel.SetText then
            bodyLabel:SetText(text)
        end
    end
end

local function HookInteractionClass(cls)
    if type(cls) ~= "table" or cls._rpquestHooked then
        return false
    end
    if type(cls.PopulateChatterOptions) ~= "function"
        or type(cls.PopulateChatterOption) ~= "function"
        or type(cls.FinalizeChatterOptions) ~= "function" then
        return false
    end

    cls._rpquestHooked = true
    local origPopulateOptions = cls.PopulateChatterOptions
    local origPopulateOption = cls.PopulateChatterOption
    local origFinalize = cls.FinalizeChatterOptions

    local state = {
        active = false,
        injected = false,
        offset = 0,
        match = nil,
        isMesmerized = false,
    }

    local function BuildDialogueOptionCallback(interactionSelf, controlID, match, seenKey, method)
        local responseText = match.response
        local questId = match.questId
        local dialogueIndex = match.dialogueIndex
        return function()
            if seenKey then
                seenDialogues[seenKey] = true
                vampireMesmerizePending[seenKey] = nil
            end
            DisplayDialogueResponse(interactionSelf, responseText)
            ApplySeenOptionColor(interactionSelf, controlID)
            if questId and dialogueIndex then
                local ok, quest, isCompleted, triggeredDialogue, questFailed, failReason = Addon.QuestRepository:MarkDialogueTriggered(
                    questId,
                    dialogueIndex,
                    { method = method }
                )
                if ok and quest then
                    if questFailed then
                        Addon.Announcements:AnnounceQuestFailed(quest, nil, failReason)
                    elseif isCompleted then
                        Addon.Announcements:AnnounceQuestCompleted(quest)
                    else
                        Addon.Announcements:AnnounceDialogueProgress(quest, triggeredDialogue)
                    end
                    if not questFailed and triggeredDialogue and triggeredDialogue.parchmentEnabled == true and Addon.Announcements.ShowDialogueParchment then
                        Addon.Announcements:ShowDialogueParchment(quest, triggeredDialogue, { autoOpen = true, allowDuringInteraction = true })
                    end
                end
            end
        end
    end

    cls.PopulateChatterOptions = function(interactionSelf, optionCount, backToTOCOption)
        local npcName = GetUnitName("interact") or ""
        local zoneId = GetCurrentPlayerZoneId()
        local match = Addon.QuestRepository:FindDialogueForActiveQuest(npcName, zoneId)

        state.active = (match ~= nil)
        state.injected = false
        state.offset = 0
        state.match = match
        state.isMesmerized = (match ~= nil) and (IsUnitMesmerized("interact") or IsUnitMesmerized("reticleover") or HasRecentMesmerizeRefusal(GetSeenDialogueKey(match)))
        state.importantOptions = nil

        local finalCount, importantOptions = origPopulateOptions(interactionSelf, optionCount, backToTOCOption)
        local totalOffset = state.offset

        state.active = false
        state.match = nil
        state.isMesmerized = false
        state.importantOptions = nil

        return (finalCount or 0) + totalOffset, importantOptions
    end

    cls.PopulateChatterOption = function(
        interactionSelf,
        controlID,
        optionIndex,
        optionText,
        optionType,
        optionalArg,
        isImportant,
        chosenBefore,
        importantOptions,
        teleportNPCId,
        waypointIdTable,
        dialogueTone
    )
        local maxOptions = MAX_CHATTER_OPTIONS or 10
        state.importantOptions = state.importantOptions or importantOptions
        if state.active and not state.injected and optionType == CHATTER_GOODBYE then
            state.injected = true
            if controlID and controlID < maxOptions then
                local match = state.match
                local injectedText = match.clue
                local seenKey = GetSeenDialogueKey(match)
                local wasChosenBefore = (match.executed == true) or ((seenKey and seenDialogues[seenKey]) == true)
                local injectedControlID = controlID
                local method = state.isMesmerized and "mesmerize" or "dialogue"
                local callback = BuildDialogueOptionCallback(interactionSelf, injectedControlID, match, seenKey, method)
                origPopulateOption(
                    interactionSelf,
                    injectedControlID,
                    callback,
                    injectedText,
                    CHATTER_TALK_CHOICE,
                    nil,
                    false,
                    wasChosenBefore,
                    importantOptions
                )
                state.offset = 1
            end
        end

        local targetID = (controlID or 1) + state.offset
        if targetID > maxOptions then
            return 0
        end

        return origPopulateOption(
            interactionSelf,
            targetID,
            optionIndex,
            optionText,
            optionType,
            optionalArg,
            isImportant,
            chosenBefore,
            importantOptions,
            teleportNPCId,
            waypointIdTable,
            dialogueTone
        )
    end

    cls.FinalizeChatterOptions = function(interactionSelf, optionCount)
        local maxOptions = MAX_CHATTER_OPTIONS or 10
        if state.active and not state.injected and state.match then
            local nextID = (optionCount or 0) + 1
            if nextID <= maxOptions then
                state.injected = true
                local match = state.match
                local seenKey = GetSeenDialogueKey(match)
                local wasChosenBefore = (match.executed == true) or ((seenKey and seenDialogues[seenKey]) == true)
                local method = state.isMesmerized and "mesmerize" or "dialogue"
                local callback = BuildDialogueOptionCallback(interactionSelf, nextID, match, seenKey, method)
                origPopulateOption(
                    interactionSelf,
                    nextID,
                    callback,
                    match.clue,
                    CHATTER_TALK_CHOICE,
                    nil,
                    false,
                    wasChosenBefore,
                    state.importantOptions
                )
                state.offset = state.offset + 1
            end
        end
        return origFinalize(interactionSelf, (optionCount or 0) + state.offset)
    end

    return true
end

function DialogueInjector:OnChatterBegin()
    local npcName = GetUnitName("interact")
    if type(npcName) ~= "string" or npcName == "" then
        return nil
    end
    local zoneId = GetCurrentPlayerZoneId()
    if not SCENE_MANAGER:IsShowing("worldMap")
        and not SCENE_MANAGER:IsShowing("gamepad_worldMap")
        and not DoesCurrentMapMatchMapForPlayerLocation() then
        SetMapToPlayerLocation()
    end
    local mapMatchesPlayer = (DoesCurrentMapMatchMapForPlayerLocation() == true)
    local mapId = nil
    local px = nil
    local py = nil
    local mapName = nil
    local poiIndex, masterPoiCompleted = nil, nil
    if mapMatchesPlayer then
        mapId = GetCurrentMapId() or 0
        px, py = GetMapPlayerPosition("player")
        mapName = GetMapName()
        if px and py then
            poiIndex, masterPoiCompleted = Addon.WorldProfile:FindNearestZonePOI(zoneId, px, py)
        end
    end
    return Addon.QuestRepository:SetLastInteractedNpc(npcName, zoneId, poiIndex, masterPoiCompleted, mapId, px, py, mapName)
end

function DialogueInjector:InstallHooks()
    HookInteractionClass(_G["ZO_Interaction"])
    HookInteractionClass(_G["ZO_GamepadInteraction"])
end

function DialogueInjector:ClearSeenDialoguesForQuest(questId)
    if not questId then return end
    local prefix = tostring(questId) .. ":"
    for key in pairs(seenDialogues) do
        if key:sub(1, #prefix) == prefix then
            seenDialogues[key] = nil
        end
    end
    for key in pairs(vampireWarningCooldowns) do
        if key:sub(1, #prefix) == prefix then
            vampireWarningCooldowns[key] = nil
        end
    end
    for key in pairs(vampireMesmerizePending) do
        if key:sub(1, #prefix) == prefix then
            vampireMesmerizePending[key] = nil
        end
    end
end

local function ClassifyRefusedReticleNpc(interactTargetName)
    if not DoesUnitExist("reticleover") or IsUnitPlayer("reticleover") or IsUnitDead("reticleover") then
        return false, false
    end
    local repo = Addon.QuestRepository
    local reticleName = repo:NormalizeName(GetUnitName("reticleover") or ""):lower()
    local targetName = repo:NormalizeName(interactTargetName or ""):lower()
    if reticleName == "" or reticleName ~= targetName then
        return false, false
    end

    local isAttackable = IsUnitAttackable("reticleover")
    local isInvulnGuard = IsUnitInvulnerableGuard("reticleover")
    local rawCaption = GetUnitCaption("reticleover") or ""
    local hasOccupation = (rawCaption:gsub("^%s+", ""):gsub("%s+$", "") ~= "")
    local canMesmerize = (not isAttackable) and hasOccupation and (not isInvulnGuard)

    local reaction = GetUnitReaction("reticleover")
    local isAllied = (reaction == UNIT_REACTION_PLAYER_ALLY)
        or (reaction == UNIT_REACTION_COMPANION)
        or (reaction == UNIT_REACTION_NPC_ALLY)
    local canFeed = isAttackable
        and (not isAllied)
        and (not isInvulnGuard)
        and (not IsUnitJusticeGuard("reticleover"))
        and (not IsUnitLivestock("reticleover"))

    return canMesmerize, canFeed
end

function DialogueInjector:OnClientInteractResult(result, interactTargetName)
    if result ~= CLIENT_INTERACT_RESULT_FEARFUL_VAMPIRE
        and result ~= CLIENT_INTERACT_RESULT_SHUNNED_FEARFUL_VAMPIRE then
        return false
    end
    local targetName = (type(interactTargetName) == "string" and interactTargetName ~= "")
        and interactTargetName
        or (DoesUnitExist("reticleover") and GetUnitName("reticleover") or "")
    if targetName == "" then
        return false
    end

    local zoneId = GetCurrentPlayerZoneId()
    local match = Addon.QuestRepository:FindDialogueForActiveQuest(targetName, zoneId)
    if not match or match.executed == true then
        return false
    end

    local cooldownKey = GetSeenDialogueKey(match)
    local now = GetTimeStamp() or 0
    local lastWarnedAt = cooldownKey and vampireWarningCooldowns[cooldownKey] or nil
    if lastWarnedAt and (now - lastWarnedAt) < VAMPIRE_WARNING_COOLDOWN_SEC then
        return false
    end

    if cooldownKey then
        vampireWarningCooldowns[cooldownKey] = now
    end

    local canMesmerize, canFeed = ClassifyRefusedReticleNpc(targetName)
    local hasVampireAlt = (match.vampireAltEnabled == true)

    if canMesmerize then
        if cooldownKey then
            vampireMesmerizePending[cooldownKey] = now
        end
        Addon.Announcements:AnnounceVampireInteractRefusal("mesmerize")
    elseif canFeed and hasVampireAlt then
        Addon.Announcements:AnnounceVampireInteractRefusal("feed")
    else
        Addon.Announcements:AnnounceVampireInteractRefusal("default")
    end
    return true
end

function DialogueInjector:Initialize()
    if self.isInitialized then return end
    self.isInitialized = true

    self:InstallHooks()

    EVENT_MANAGER:RegisterForEvent(LISTENER_NAME, EVENT_CHATTER_BEGIN, function()
        self:OnChatterBegin()
    end)

    EVENT_MANAGER:RegisterForEvent(LISTENER_NAME, EVENT_CLIENT_INTERACT_RESULT, function(_eventCode, result, interactTargetName)
        self:OnClientInteractResult(result, interactTargetName)
    end)

    if Addon.QuestRepository and Addon.QuestRepository.RegisterListener then
        Addon.QuestRepository:RegisterListener(function(evType, payload)
            if evType == "QUEST_IMPORTED" or evType == "ACTIVE_QUEST_CHANGED" or evType == "QUEST_ACCEPTED" then
                self:InstallHooks()
            elseif (evType == "QUEST_RESET" or evType == "QUEST_UPDATED") and type(payload) == "table" then
                self:ClearSeenDialoguesForQuest(payload.id)
            end
        end)
    end
end
