-- Ref: docs/adr/0002-modelo-de-dominio-captura-y-codec-de-comparticion.md
-- Ref: docs/adr/0004-objetivos-multiples-inferidos-por-reticula.md
-- Ref: docs/adr/0014-areas-por-objetivo-mensajes-eliminacion-y-visibilidad-mapa.md
-- Ref: docs/adr/0017-objetivos-duelo-jugadores-y-event-duel-finished.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.CombatTracker = {}
local CombatTracker = Addon.CombatTracker

local LISTENER_DIED = "RPQuest_CombatTracker_Died"
local LISTENER_DIED_XP = "RPQuest_CombatTracker_DiedXP"
local LISTENER_DUEL_FINISHED = "RPQuest_CombatTracker_DuelFinished"
local LISTENER_JUSTICE_BOUNTY = "RPQuest_Justice_Bounty"
local LISTENER_SYNERGY = "RPQuest_CombatTracker_Synergy"
local MAX_RECENT_KILLED_UNITS = 32
local VAMPIRE_FEED_SYNERGY_WINDOW_SEC = 8

local function IsVampireFeedIcon(iconPath)
    if type(iconPath) ~= "string" or iconPath == "" then
        return false
    end
    local lower = iconPath:lower()
    return lower:find("vampire", 1, true) ~= nil and lower:find("feed", 1, true) ~= nil
end

local function IsBladeOfWoeIcon(iconPath)
    if type(iconPath) ~= "string" or iconPath == "" then
        return false
    end
    local lower = iconPath:lower()
    return lower:find("darkbrotherhood", 1, true) ~= nil or lower:find("woe", 1, true) ~= nil
end

local function HasPendingVampireFeedDialogue(quest)
    if not quest or quest.completed or quest.failed or type(quest.dialogues) ~= "table" then
        return false
    end
    for _, dlg in ipairs(quest.dialogues) do
        if type(dlg) == "table" and dlg.vampireAltEnabled == true and dlg.executed ~= true then
            return true
        end
    end
    return false
end

local function ResolveKillSourceAndCoopContext(sourceType)
    local isLocalSource = (sourceType == COMBAT_UNIT_TYPE_PLAYER)
        or (sourceType == COMBAT_UNIT_TYPE_PLAYER_PET)
        or (sourceType == COMBAT_UNIT_TYPE_PLAYER_COMPANION)
    local hasCoop, coopPositions = false, nil
    if Addon.CoopTracker and (isLocalSource or sourceType == COMBAT_UNIT_TYPE_GROUP) then
        hasCoop, coopPositions = Addon.CoopTracker:HasInRangeCoopMember()
    end
    if isLocalSource then
        return true, hasCoop, coopPositions
    end
    if sourceType == COMBAT_UNIT_TYPE_GROUP and hasCoop then
        return true, true, coopPositions
    end
    return false, false, nil
end

local function RegisterDeathFilter(listenerName, expectedResult, callback)
    EVENT_MANAGER:UnregisterForEvent(listenerName, EVENT_COMBAT_EVENT)
    if not expectedResult then return end
    EVENT_MANAGER:RegisterForEvent(listenerName, EVENT_COMBAT_EVENT, callback)
    EVENT_MANAGER:AddFilterForEvent(listenerName, EVENT_COMBAT_EVENT, REGISTER_FILTER_COMBAT_RESULT, expectedResult)
    EVENT_MANAGER:AddFilterForEvent(listenerName, EVENT_COMBAT_EVENT, REGISTER_FILTER_IS_ERROR, false)
end

function CombatTracker:UpdateJusticeRegistration(activeQuest)
    local modes = Addon.Constants.STEALTH_MODE
    local stealthMode = activeQuest and activeQuest.stealthMode
    local shouldTrack = (activeQuest ~= nil)
        and not activeQuest.completed
        and not activeQuest.failed
        and (stealthMode == modes.OPTIONAL or stealthMode == modes.REQUIRED)
        and not activeQuest.wasDetected

    if not shouldTrack then
        if self._isJusticeRegistered then
            EVENT_MANAGER:UnregisterForEvent(LISTENER_JUSTICE_BOUNTY, EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED)
            self._isJusticeRegistered = false
        end
        return
    end

    if self._isJusticeRegistered then return end

    self._bountyHandler = self._bountyHandler or function(eventCode, oldBounty, newBounty, isInitialize)
        self:OnJusticeBountyUpdated(eventCode, oldBounty, newBounty, isInitialize)
    end

    EVENT_MANAGER:RegisterForEvent(LISTENER_JUSTICE_BOUNTY, EVENT_JUSTICE_BOUNTY_PAYOFF_AMOUNT_UPDATED, self._bountyHandler)
    self._isJusticeRegistered = true
end

local function HasPendingDuelTarget(quest)
    if not quest or quest.completed or quest.failed or type(quest.targets) ~= "table" then
        return false
    end
    for _, t in ipairs(quest.targets) do
        if t.isPlayer == true and (t.currentCount or 0) < (t.requiredCount or 1) then
            return true
        end
    end
    return false
end

function CombatTracker:UpdateDuelRegistration(activeQuest)
    local shouldTrack = HasPendingDuelTarget(activeQuest)
    if not shouldTrack then
        if self._isDuelRegistered then
            EVENT_MANAGER:UnregisterForEvent(LISTENER_DUEL_FINISHED, EVENT_DUEL_FINISHED)
            self._isDuelRegistered = false
        end
        return
    end

    if self._isDuelRegistered then return end

    self._duelHandler = self._duelHandler or function(...)
        self:OnDuelFinished(...)
    end
    EVENT_MANAGER:RegisterForEvent(LISTENER_DUEL_FINISHED, EVENT_DUEL_FINISHED, self._duelHandler)
    self._isDuelRegistered = true
end

function CombatTracker:UpdateSynergyRegistration(activeQuest)
    local shouldTrack = HasPendingVampireFeedDialogue(activeQuest)
    if not shouldTrack then
        if self._isSynergyRegistered then
            EVENT_MANAGER:UnregisterForEvent(LISTENER_SYNERGY, EVENT_SYNERGY_ABILITY_CHANGED)
            self._isSynergyRegistered = false
        end
        return
    end

    if self._isSynergyRegistered then return end

    self._synergyHandler = self._synergyHandler or function()
        self:OnSynergyAbilityChanged()
    end
    EVENT_MANAGER:RegisterForEvent(LISTENER_SYNERGY, EVENT_SYNERGY_ABILITY_CHANGED, self._synergyHandler)
    self._isSynergyRegistered = true
end

function CombatTracker:OnSynergyAbilityChanged()
    local hasSynergy, _, iconFilename = GetCurrentSynergyInfo()
    if not hasSynergy or not IsVampireFeedIcon(iconFilename) then
        return
    end

    local _, sIcon, _, _, synergyAbilityId = GetSynergyInfoAtIndex(1)
    if synergyAbilityId and synergyAbilityId > 0 and (IsVampireFeedIcon(sIcon) or sIcon == iconFilename) then
        self._knownFeedAbilityIds = self._knownFeedAbilityIds or {}
        self._knownFeedAbilityIds[synergyAbilityId] = true
    end

    if DoesUnitExist("reticleover") and not IsUnitPlayer("reticleover") and not IsUnitDead("reticleover") then
        local npcKey = Addon.QuestRepository:NormalizeName(GetUnitName("reticleover") or ""):lower()
        if npcKey ~= "" then
            self._recentFeedSynergy = {
                npcKey = npcKey,
                timestamp = GetTimeStamp() or 0,
            }
        end
    end
end

function CombatTracker:UpdateRegistration()
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    self:UpdateJusticeRegistration(activeQuest)
    self:UpdateDuelRegistration(activeQuest)
    self:UpdateSynergyRegistration(activeQuest)

    local hasActiveQuest = (activeQuest ~= nil)
    if not hasActiveQuest then
        if self._isRegistered then
            EVENT_MANAGER:UnregisterForEvent(LISTENER_DIED, EVENT_COMBAT_EVENT)
            EVENT_MANAGER:UnregisterForEvent(LISTENER_DIED_XP, EVENT_COMBAT_EVENT)
            self._isRegistered = false
        end
        return
    end

    if self._isRegistered then return end

    self._combatHandler = self._combatHandler or function(...)
        self:OnCombatEvent(...)
    end
    RegisterDeathFilter(LISTENER_DIED, ACTION_RESULT_DIED, self._combatHandler)
    RegisterDeathFilter(LISTENER_DIED_XP, ACTION_RESULT_DIED_XP, self._combatHandler)
    self._isRegistered = true
end

function CombatTracker:Initialize()
    self._isRegistered = false
    self._isDuelRegistered = false
    self._isJusticeRegistered = false
    self._isSynergyRegistered = false
    self._knownFeedAbilityIds = self._knownFeedAbilityIds or {}
    self._recentFeedSynergy = nil
    self._recentKilledOrder = {}
    self._recentKilledSet = {}
    self._recentKilledCursor = 0
    if not self._repoListenerAdded then
        Addon.QuestRepository:RegisterListener(function(eventType)
            if eventType ~= "DRAFT_UPDATED" and eventType ~= "DRAFT_TARGET_CAPTURED" then
                self:UpdateRegistration()
            end
        end)
        self._repoListenerAdded = true
    end

    self:UpdateRegistration()
end

function CombatTracker:MarkUnitKilled(targetUnitId)
    if not targetUnitId or targetUnitId <= 0 then return end
    self._recentKilledOrder = self._recentKilledOrder or {}
    self._recentKilledSet = self._recentKilledSet or {}
    if self._recentKilledSet[targetUnitId] then return end

    local cursor = ((self._recentKilledCursor or 0) % MAX_RECENT_KILLED_UNITS) + 1
    self._recentKilledCursor = cursor
    local evicted = self._recentKilledOrder[cursor]
    if evicted then
        self._recentKilledSet[evicted] = nil
    end
    self._recentKilledOrder[cursor] = targetUnitId
    self._recentKilledSet[targetUnitId] = true
end

local function GetAreaContextIfNeeded(quest)
    if not quest then return nil end
    local hasMapConstraint = (quest.mapId and quest.mapId > 0) or (quest.zoneId and quest.zoneId > 0)
    if not hasMapConstraint then
        return nil
    end
    return Addon.TargetCapture:GetPlayerMapContext(false, false)
end

local function BuildTargetPlayerContext(matchedTarget, coopPositions)
    if not Addon.QuestRepository:HasTargetLocation(matchedTarget) then
        return nil
    end
    local pZone, pWorldX, _, pWorldZ = GetUnitWorldPosition("player")
    if Addon.QuestRepository:IsPlayerInsideTargetLocation(matchedTarget, pZone, pWorldX, pWorldZ) then
        return {
            worldZoneId = pZone,
            worldX = pWorldX,
            worldZ = pWorldZ,
        }
    end
    if type(coopPositions) == "table" then
        for _, pos in ipairs(coopPositions) do
            if Addon.QuestRepository:IsPlayerInsideTargetLocation(matchedTarget, pos.zoneId, pos.worldX, pos.worldZ) then
                return {
                    worldZoneId = pos.zoneId,
                    worldX = pos.worldX,
                    worldZ = pos.worldZ,
                }
            end
        end
    end
    return {
        worldZoneId = pZone,
        worldX = pWorldX,
        worldZ = pWorldZ,
    }
end

local function AnnounceTargetOutcome(recorded, updatedQuest, justCompleted, finalTarget, questFailed, customMsgText)
    if questFailed and updatedQuest then
        Addon.Announcements:AnnounceQuestFailed(updatedQuest, finalTarget, customMsgText)
        return true
    end
    if not recorded or not updatedQuest then
        return false
    end

    if justCompleted then
        Addon.Announcements:AnnounceQuestCompleted(updatedQuest, finalTarget)
    else
        Addon.Announcements:AnnounceQuestProgress(updatedQuest, finalTarget)
    end
    if type(customMsgText) == "string" and customMsgText ~= "" then
        Addon.Announcements:AnnounceTargetCustomMessage(updatedQuest, finalTarget, customMsgText)
    end
    return true
end

local function IsVampireFeedKill(self, targetName, abilityId)
    local numAbilityId = tonumber(abilityId) or 0
    local abilityIcon = (numAbilityId > 0) and GetAbilityIcon(numAbilityId) or ""
    if numAbilityId > 0 then
        if (self._knownFeedAbilityIds and self._knownFeedAbilityIds[numAbilityId]) or IsVampireFeedIcon(abilityIcon) then
            return true
        end
        if IsBladeOfWoeIcon(abilityIcon) then
            return false
        end
    end

    local recent = self._recentFeedSynergy
    if type(recent) == "table" and recent.npcKey and recent.npcKey ~= "" then
        local targetKey = Addon.QuestRepository:NormalizeName(targetName or ""):lower()
        local now = GetTimeStamp() or 0
        if targetKey == recent.npcKey and (now - (recent.timestamp or 0)) <= VAMPIRE_FEED_SYNERGY_WINDOW_SEC then
            if numAbilityId == 0 or abilityIcon == "" then
                return true
            end
        end
    end

    return false
end

local function TryResolveVampireFeedDialogue(self, sourceType, hasCoop, targetName, abilityId)
    if sourceType ~= COMBAT_UNIT_TYPE_PLAYER and not (sourceType == COMBAT_UNIT_TYPE_GROUP and hasCoop) then
        return false
    end
    if not IsVampireFeedKill(self, targetName, abilityId) then
        return false
    end

    local pZone = GetUnitWorldPosition("player") or 0
    local feedQuest, dialogueIndex = Addon.QuestRepository:FindPendingVampireFeedDialogue(targetName, pZone)
    if not feedQuest or not dialogueIndex then
        return false
    end

    if self._recentFeedSynergy then
        self._recentFeedSynergy = nil
    end

    local ok, quest, isCompleted, triggeredDialogue, questFailed, failReason = Addon.QuestRepository:MarkDialogueTriggered(
        feedQuest.id,
        dialogueIndex,
        { viaVampireAlt = true, method = "feed" }
    )
    if not ok or not quest then
        return false
    end

    if questFailed then
        Addon.Announcements:AnnounceQuestFailed(quest, nil, failReason)
    elseif isCompleted then
        Addon.Announcements:AnnounceQuestCompleted(quest)
    else
        Addon.Announcements:AnnounceDialogueProgress(quest, triggeredDialogue)
    end
    if not questFailed and triggeredDialogue and Addon.Announcements.AnnounceDialogueVampireFeed then
        Addon.Announcements:AnnounceDialogueVampireFeed(quest, triggeredDialogue)
    end
    return true
end

function CombatTracker:OnCombatEvent(_eventCode, result, isError, _abilityName, _abilityGraphic,
                                     _abilityActionSlotType, _sourceName, sourceType, targetName,
                                     _targetType, _hitValue, _powerType, _damageType, _log,
                                     _sourceUnitId, targetUnitId, abilityId)
    if isError then return end

    local isDeath = (result == ACTION_RESULT_DIED) or (result == ACTION_RESULT_DIED_XP)

    if not isDeath then
        return
    end

    local allowedSource, hasCoop, coopPositions = ResolveKillSourceAndCoopContext(sourceType)
    if not allowedSource then
        return
    end

    if targetUnitId and targetUnitId > 0 and self._recentKilledSet and self._recentKilledSet[targetUnitId] then
        return
    end

    local resolvedFeed = TryResolveVampireFeedDialogue(self, sourceType, hasCoop, targetName, abilityId)

    local activeQuest, matchedTarget = Addon.QuestRepository:FindPendingTarget(targetName, false)
    if not activeQuest or not matchedTarget then
        if resolvedFeed then
            self:MarkUnitKilled(targetUnitId)
        end
        return
    end

    local playerContext = BuildTargetPlayerContext(matchedTarget, coopPositions)
    local recorded, updatedQuest, justCompleted, finalTarget, questFailed, customMsgText = Addon.QuestRepository:RecordTargetEliminated(
        targetName, playerContext, activeQuest, matchedTarget
    )
    if AnnounceTargetOutcome(recorded, updatedQuest, justCompleted, finalTarget, questFailed, customMsgText) or resolvedFeed then
        self:MarkUnitKilled(targetUnitId)
    end
end

function CombatTracker:OnDuelFinished(_eventCode, duelResult, wasLocalPlayersResult, opponentCharacterName)
    local isLocalVictory = (duelResult == DUEL_RESULT_WON and wasLocalPlayersResult == true)
        or (duelResult == DUEL_RESULT_FORFEIT and wasLocalPlayersResult == false)
    if not isLocalVictory then
        return
    end

    local activeQuest, matchedTarget = Addon.QuestRepository:FindPendingTarget(opponentCharacterName, true)
    if not activeQuest or not matchedTarget then
        return
    end

    local playerContext = BuildTargetPlayerContext(matchedTarget)
    local recorded, updatedQuest, justCompleted, finalTarget, questFailed, customMsgText = Addon.QuestRepository:RecordTargetEliminated(
        opponentCharacterName, playerContext, activeQuest, matchedTarget
    )
    AnnounceTargetOutcome(recorded, updatedQuest, justCompleted, finalTarget, questFailed, customMsgText)
end

function CombatTracker:HandleJusticeViolation()
    local activeQuest = Addon.QuestRepository:GetActiveQuest()
    local modes = Addon.Constants.STEALTH_MODE
    if not activeQuest or activeQuest.completed or activeQuest.failed or activeQuest.wasDetected then
        return
    end
    if activeQuest.stealthMode ~= modes.OPTIONAL and activeQuest.stealthMode ~= modes.REQUIRED then
        return
    end
    local playerContext = GetAreaContextIfNeeded(activeQuest)
    local recorded, updatedQuest, questFailed = Addon.QuestRepository:RecordPlayerDetected(playerContext)
    if recorded and updatedQuest then
        if questFailed then
            Addon.Announcements:AnnounceQuestFailed(updatedQuest, nil, Addon.Locale:Get("ALERT_QUEST_FAILED_STEALTH"))
        else
            Addon.Announcements:ShowAlert(Addon.Locale:Get("ALERT_STEALTH_DETECTED"), true)
        end
    end
end

function CombatTracker:OnJusticeBountyUpdated(_eventCode, oldBounty, newBounty, isInitialize)
    if isInitialize then return end
    if type(newBounty) ~= "number" or type(oldBounty) ~= "number" or newBounty <= oldBounty then
        return
    end
    self:HandleJusticeViolation()
end
