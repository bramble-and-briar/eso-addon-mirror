-- Ref: docs/adr/0001-arquitectura-modular-zero-dependency-y-savedvars-por-personaje.md
-- Ref: docs/adr/0005-separacion-misiones-preparacion-y-juego.md
-- Ref: docs/adr/0006-puntos-de-descubrimiento-ocultos.md
-- Ref: docs/adr/0007-dialogos-inyectados-en-npcs-nativos.md
-- Ref: docs/adr/0015-separacion-ciclo-de-vida-y-estado-de-resolucion.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0019-protocolo-world-profile-rpqw1-y-sincronizacion-correo.md
-- Ref: docs/adr/0020-comparticion-cooperativa-grupo-tether-y-atribucion.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md
-- Ref: docs/adr/0025-regla-unificada-completado-obligatorio-y-fallo.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.QuestLifecycle = {}
local QuestLifecycle = Addon.QuestLifecycle

local VALID_LIFECYCLE = {
    draft = true,
    sent = true,
    received = true,
}

local VALID_RESOLUTION = {
    accepted = true,
    rejected = true,
    completed = true,
    failed = true,
}

local function EvaluateAxis(items, isCompletedFn, isMandatoryFn)
    if type(items) ~= "table" or #items == 0 then
        return false, false, true, true
    end
    local hasMandatory = false
    local allMandatoryDone = true
    local allPresentDone = true
    for _, item in ipairs(items) do
        local done = isCompletedFn(item)
        if not done then
            allPresentDone = false
        end
        if isMandatoryFn(item) then
            hasMandatory = true
            if not done then
                allMandatoryDone = false
            end
        end
    end
    return true, hasMandatory, allMandatoryDone, allPresentDone
end

local function IsTargetCompleted(t)
    return (t.currentCount or 0) >= (t.requiredCount or 1)
end

local function IsTargetMandatory(t)
    return t.optional ~= true
end

local function IsDiscoveryCompleted(d)
    return d.discovered == true
end

local function IsDiscoveryMandatory(d)
    return d.required == true
end

local function IsDialogueCompleted(dlg)
    return dlg.executed == true
end

local function IsDialogueMandatory(dlg)
    return dlg.required == true
end

local function CheckQuestTable(arg)
    return type(arg) == "table" and (
        arg.targets ~= nil
        or arg.discoveries ~= nil
        or arg.dialogues ~= nil
        or arg.id ~= nil
        or arg.title ~= nil
    )
end

-- Ref: docs/adr/0025-regla-unificada-completado-obligatorio-y-fallo.md
function QuestLifecycle:AreAllObjectivesCompleted(_repo, questOrTargets, discoveriesArg, dialoguesArg)
    local targets, discoveries, dialogues
    if discoveriesArg == nil and dialoguesArg == nil and CheckQuestTable(questOrTargets) then
        targets = questOrTargets.targets
        discoveries = questOrTargets.discoveries
        dialogues = questOrTargets.dialogues
    else
        targets = questOrTargets
        discoveries = discoveriesArg
        dialogues = dialoguesArg
    end

    local hasTargets, tMand, tMandDone, tAllDone = EvaluateAxis(targets, IsTargetCompleted, IsTargetMandatory)
    local hasDiscoveries, dMand, dMandDone, dAllDone = EvaluateAxis(discoveries, IsDiscoveryCompleted, IsDiscoveryMandatory)
    local hasDialogues, gMand, gMandDone, gAllDone = EvaluateAxis(dialogues, IsDialogueCompleted, IsDialogueMandatory)

    if not hasTargets and not hasDiscoveries and not hasDialogues then
        return false
    end
    if tMand or dMand or gMand then
        return tMandDone and dMandDone and gMandDone
    end
    return tAllDone and dAllDone and gAllDone
end

-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0025-regla-unificada-completado-obligatorio-y-fallo.md
function QuestLifecycle:CanManuallyCompleteQuest(repo, quest)
    if not quest or quest.completed or quest.failed or repo:IsOfferedQuest(quest) then
        return false
    end
    local hasTargets = type(quest.targets) == "table" and #quest.targets > 0
    local hasDiscoveries = type(quest.discoveries) == "table" and #quest.discoveries > 0
    local hasDialogues = type(quest.dialogues) == "table" and #quest.dialogues > 0
    return not hasTargets and not hasDiscoveries and not hasDialogues
end

function QuestLifecycle:FinalizeCompletedQuest(repo, quest)
    quest.completed = true
    if repo:GetQuestLifecycle(quest) == Addon.Constants.QUEST_LIFECYCLE.RECEIVED then
        quest.resolution = Addon.Constants.QUEST_RESOLUTION.COMPLETED
    end
    if repo.savedVars.activeQuestId == quest.id then
        repo.savedVars.activeQuestId = nil
    end
    repo:InvalidateActiveTargetCache()
end

function QuestLifecycle:FinalizeFailedQuest(repo, quest)
    quest.failed = true
    if repo:GetQuestLifecycle(quest) == Addon.Constants.QUEST_LIFECYCLE.RECEIVED then
        quest.resolution = Addon.Constants.QUEST_RESOLUTION.FAILED
    end
    if repo.savedVars and repo.savedVars.activeQuestId == quest.id then
        repo.savedVars.activeQuestId = nil
    end
    repo:InvalidateActiveTargetCache()
    repo:NotifyListeners("QUEST_FAILED", quest)
end

-- Ref: docs/adr/0025-regla-unificada-completado-obligatorio-y-fallo.md
function QuestLifecycle:ResolveQuestCompletion(repo, quest, preNotifyEvent)
    if preNotifyEvent then
        repo:NotifyListeners(preNotifyEvent, quest)
    end
    self:FinalizeCompletedQuest(repo, quest)
    repo:NotifyListeners("QUEST_COMPLETED", quest)
    return true, false, nil
end

function QuestLifecycle:CompleteQuest(repo, questId)
    local quest = repo:GetQuestById(questId)
    if not repo:CanManuallyCompleteQuest(quest) then
        return false, nil, false, nil
    end
    local completedOk, questFailed, failReason = self:ResolveQuestCompletion(repo, quest)
    return completedOk, quest, questFailed, failReason
end

function QuestLifecycle:GetQuestLifecycle(_repo, quest)
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    if type(quest) ~= "table" then
        return lifecycles.DRAFT
    end
    if VALID_LIFECYCLE[quest.lifecycle] then
        return quest.lifecycle
    end
    if quest.role == Addon.Constants.QUEST_ROLE.PREPARED then
        local hasSent = (type(quest.sentTo) == "string" and quest.sentTo ~= "")
            or type(quest.lastResult) == "table"
            or (type(quest.deliveries) == "table" and #quest.deliveries > 0)
        return hasSent and lifecycles.SENT or lifecycles.DRAFT
    end
    return lifecycles.RECEIVED
end

function QuestLifecycle:GetQuestResolution(repo, quest)
    if type(quest) ~= "table" then
        return nil, nil
    end
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    local lifecycle = repo:GetQuestLifecycle(quest)
    if lifecycle == lifecycles.DRAFT then
        return nil, nil
    elseif lifecycle == lifecycles.SENT then
        local res = VALID_RESOLUTION[quest.resolution] and quest.resolution or nil
        if res ~= nil then
            return res, quest.lastResult
        end
        return nil, { recipient = quest.sentTo, sentAt = quest.sentAt }
    else
        local res = VALID_RESOLUTION[quest.resolution] and quest.resolution or nil
        return res, nil
    end
end

function QuestLifecycle:IsPreparedQuest(repo, quest)
    if type(quest) ~= "table" then
        return false
    end
    local lifecycle = repo:GetQuestLifecycle(quest)
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    return lifecycle == lifecycles.DRAFT or lifecycle == lifecycles.SENT or quest.role == Addon.Constants.QUEST_ROLE.PREPARED
end

function QuestLifecycle:IsOfferedQuest(repo, quest)
    if type(quest) ~= "table" then
        return false
    end
    return repo:GetQuestLifecycle(quest) == Addon.Constants.QUEST_LIFECYCLE.RECEIVED
        and repo:GetQuestResolution(quest) == nil
end

function QuestLifecycle:AcceptOfferedQuest(repo, questId)
    local q = repo:GetQuestById(questId)
    if not q or not repo:IsOfferedQuest(q) then
        return false, nil
    end
    q.status = Addon.Constants.QUEST_STATUS.ACTIVE
    q.resolution = Addon.Constants.QUEST_RESOLUTION.ACCEPTED
    repo:SetActiveQuest(q.id)
    repo:NotifyListeners("QUEST_ACCEPTED", q)
    return true, q
end

function QuestLifecycle:RejectOfferedQuest(repo, questId)
    local q = repo:GetQuestById(questId)
    if not q or q.isTutorial == true or not repo:IsOfferedQuest(q) then
        return false, nil
    end
    q.resolution = Addon.Constants.QUEST_RESOLUTION.REJECTED
    repo:DeleteQuest(q.id)
    repo:NotifyListeners("QUEST_REJECTED", q)
    return true, q
end

function QuestLifecycle:GetActiveQuest(repo)
    if not repo.savedVars or not repo.savedVars.activeQuestId then
        return nil
    end
    local q = repo:GetQuestById(repo.savedVars.activeQuestId)
    if q and not q.completed and not q.failed and not repo:IsOfferedQuest(q) then
        return q
    end
    return nil
end

function QuestLifecycle:HasPlayableObjectives(_repo, quest)
    return type(quest) == "table"
end

function QuestLifecycle:CanShareQuestCoop(repo, quest)
    if type(quest) ~= "table" then
        return false, "ERR_INVALID_CODE"
    end
    if repo:IsPreparedQuest(quest) or quest.isTutorial == true then
        return false, "ERR_COOP_NOT_ALLOWED"
    end
    if repo:IsOfferedQuest(quest) then
        return false, "ERR_COOP_MUST_ACCEPT_FIRST"
    end
    if quest.isCoopCopy == true or quest.allowCoop ~= true then
        return false, "ERR_COOP_NOT_ALLOWED"
    end
    if quest.completed or quest.failed then
        return false, "ERR_COOP_NOT_ALLOWED"
    end
    if quest.wasDetected == true then
        return false, "ERR_COOP_STEALTH_DETECTED"
    end
    if type(quest.coopPartners) == "table" and #quest.coopPartners > 0 then
        return false, "ERR_COOP_ALREADY_SHARED"
    end
    return true, nil
end

function QuestLifecycle:HasMissingDiscoveryMessage(_repo, quest)
    if type(quest) ~= "table" or type(quest.discoveries) ~= "table" or #quest.discoveries == 0 then
        return false
    end
    for _, d in ipairs(quest.discoveries) do
        local msg = type(d) == "table" and type(d.message) == "string"
            and d.message:gsub("^%s+", ""):gsub("%s+$", "")
            or ""
        if msg == "" then
            return true
        end
    end
    return false
end

function QuestLifecycle:SetActiveQuest(repo, questId)
    if questId == nil then
        repo.savedVars.activeQuestId = nil
        repo:InvalidateActiveTargetCache()
        repo:NotifyListeners("ACTIVE_QUEST_CHANGED", nil)
        return true
    end

    local q = repo:GetQuestById(questId)
    if not q or q.completed or q.failed or q.needsMigration or repo:IsOfferedQuest(q) then
        return false
    end
    if not repo:HasPlayableObjectives(q) then
        return false, "ERR_MISSING_TARGET"
    end
    if repo:HasMissingDiscoveryMessage(q) then
        return false, "ERR_DISCOVERY_MISSING_MSG"
    end

    local prevActive = self:GetActiveQuest(repo)
    if prevActive and prevActive.id ~= q.id and not repo:IsPreparedQuest(q) and repo:IsPreparedQuest(prevActive) then
        self:ResetQuest(repo, prevActive.id, { activate = false })
    end

    repo.savedVars.activeQuestId = q.id
    repo:InvalidateActiveTargetCache()
    repo:NotifyListeners("ACTIVE_QUEST_CHANGED", q)
    return true
end

function QuestLifecycle:ResetQuest(repo, questId, options)
    local q = repo:GetQuestById(questId)
    if not q then return false end

    local shouldActivate = not (type(options) == "table" and options.activate == false)
    if q.isTutorial == true then
        shouldActivate = false
    end
    if shouldActivate and not repo:HasPlayableObjectives(q) then
        return false, "ERR_MISSING_TARGET"
    end
    if shouldActivate and repo:HasMissingDiscoveryMessage(q) then
        return false, "ERR_DISCOVERY_MISSING_MSG"
    end

    for _, t in ipairs(q.targets or {}) do
        t.currentCount = 0
    end
    for _, d in ipairs(q.discoveries or {}) do
        d.discovered = false
        d.parchmentUnlocked = false
    end
    for _, dlg in ipairs(q.dialogues or {}) do
        dlg.executed = false
        dlg.executedMethod = nil
        dlg.parchmentUnlocked = false
        dlg.vampireAltUnlocked = false
    end
    q.completed = false
    q.failed = false
    q.wasDetected = false
    q.completionReported = false
    q.failureReported = false
    q.coopPartners = nil
    q.coopDetached = false
    q.coopEncountered = false
    if q.isTutorial == true then
        q.status = Addon.Constants.QUEST_STATUS.OFFERED
        q.resolution = nil
    elseif repo:GetQuestLifecycle(q) == Addon.Constants.QUEST_LIFECYCLE.RECEIVED and not repo:IsOfferedQuest(q) then
        q.resolution = Addon.Constants.QUEST_RESOLUTION.ACCEPTED
    end
    if repo._completionCodeCache then
        repo._completionCodeCache[questId] = nil
    end

    local wasActive = (repo.savedVars.activeQuestId == q.id)
    if shouldActivate then
        repo.savedVars.activeQuestId = q.id
    elseif wasActive then
        repo.savedVars.activeQuestId = nil
    end

    repo:InvalidateActiveTargetCache()
    repo:NotifyListeners("QUEST_RESET", q)
    if not shouldActivate and wasActive then
        repo:NotifyListeners("ACTIVE_QUEST_CHANGED", nil)
    end
    return true
end
