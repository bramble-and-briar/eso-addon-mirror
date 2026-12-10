-- Ref: docs/adr/0012-savedvars-account-wide-y-migracion-por-personaje.md
-- Ref: docs/adr/0013-protocolo-versionado-de-esquema-y-migraciones-de-misiones.md
-- Ref: docs/adr/0018-ejes-de-victoria-modo-freeform-y-objetivos-requeridos.md
-- Ref: docs/adr/0023-alternativa-vampirica-dialogos-feed-rastro-y-esquema-v10.md

RPQuest = RPQuest or {}
local Addon = RPQuest

Addon.TutorialQuest = {}
local TutorialQuest = Addon.TutorialQuest

TutorialQuest.TOTAL_STEPS = 3
TutorialQuest.SHOWCASE_VERSION = "2.0.0"

local STEP_DEFINITIONS = {
    [1] = {
        step = 1,
        icon = "search",
        zoneId = 3,
        mapId = 63,
        targetX = 0.505,
        targetY = 0.195,
        titleKey = "TUTORIAL_1_TITLE",
        descKey = "TUTORIAL_1_DESC",
        completionKey = "TUTORIAL_1_COMPLETION_MSG",
        sequentialDiscoveries = false,
        recommendHideMapAreas = true,
        parchmentEnabled = true,
        parchmentMedium = "animal_skin",
        stealthMode = function()
            return Addon.Constants.STEALTH_MODE.DISABLED
        end,
        buildTargets = function()
            return {}
        end,
        buildDiscoveries = function()
            local L = Addon.Locale
            return {
                {
                    x = 0.4883915782,
                    y = 0.2119407207,
                    worldX = 102622,
                    worldY = 16795,
                    worldZ = 296934,
                    radius = 2350,
                    zoneId = 3,
                    mapId = 63,
                    poiIndex = 35,
                    masterPoiCompleted = true,
                    message = L:Get("TUTORIAL_1_DISC_1_MSG"),
                    required = false,
                    discovered = false,
                },
                {
                    x = 0.4862702489,
                    y = 0.2325494587,
                    worldX = 102460,
                    worldY = 16728,
                    worldZ = 298536,
                    radius = 800,
                    zoneId = 3,
                    mapId = 63,
                    poiIndex = 35,
                    masterPoiCompleted = true,
                    message = L:Get("TUTORIAL_1_DISC_2_MSG"),
                    parchmentEnabled = true,
                    parchmentMedium = "note",
                    parchmentTitle = L:Get("TUTORIAL_1_DISC_2_PARCHMENT_TITLE"),
                    parchmentBody = L:Get("TUTORIAL_1_DISC_2_PARCHMENT_BODY"),
                    required = false,
                    discovered = false,
                },
            }
        end,
        buildDialogues = function()
            local L = Addon.Locale
            return {
                {
                    npcName = L:Get("TUTORIAL_1_NPC_1_NAME"),
                    zoneId = 3,
                    clue = L:Get("TUTORIAL_1_NPC_1_CLUE"),
                    response = L:Get("TUTORIAL_1_NPC_1_RESPONSE"),
                    announcementMessage = L:Get("TUTORIAL_1_NPC_1_ANNOUNCE"),
                    vampireAltEnabled = true,
                    vampireAltText = L:Get("TUTORIAL_1_NPC_1_VAMPIRE_ALT"),
                    required = false,
                    executed = false,
                },
                {
                    npcName = L:Get("TUTORIAL_1_NPC_2_NAME"),
                    zoneId = 3,
                    poiIndex = 68,
                    masterPoiCompleted = true,
                    clue = L:Get("TUTORIAL_1_NPC_2_CLUE"),
                    response = L:Get("TUTORIAL_1_NPC_2_RESPONSE"),
                    announcementMessage = L:Get("TUTORIAL_1_NPC_2_ANNOUNCE"),
                    parchmentEnabled = true,
                    parchmentMedium = "note",
                    parchmentTitle = L:Get("TUTORIAL_1_NPC_2_PARCHMENT_TITLE"),
                    parchmentBody = L:Get("TUTORIAL_1_NPC_2_PARCHMENT_BODY"),
                    required = false,
                    executed = false,
                },
            }
        end,
    },
    [2] = {
        step = 2,
        icon = "steal",
        zoneId = 3,
        mapId = 63,
        titleKey = "TUTORIAL_2_TITLE",
        descKey = "TUTORIAL_2_DESC",
        completionKey = "TUTORIAL_2_COMPLETION_MSG",
        sequentialDiscoveries = true,
        parchmentEnabled = true,
        parchmentMedium = "scroll",
        stealthMode = function()
            return Addon.Constants.STEALTH_MODE.OPTIONAL
        end,
        buildTargets = function()
            return {}
        end,
        buildDiscoveries = function()
            local L = Addon.Locale
            return {
                {
                    x = 0.5340133905,
                    y = 0.1943165213,
                    worldX = 106106,
                    worldY = 16735,
                    worldZ = 295564,
                    radius = 800,
                    zoneId = 3,
                    mapId = 63,
                    message = L:Get("TUTORIAL_2_DISC_1_MSG"),
                    required = false,
                    discovered = false,
                },
                {
                    x = 0.5646548867,
                    y = 0.1879615039,
                    worldX = 108446,
                    worldY = 17023,
                    worldZ = 295070,
                    radius = 800,
                    zoneId = 3,
                    mapId = 63,
                    message = L:Get("TUTORIAL_2_DISC_2_MSG"),
                    required = false,
                    discovered = false,
                },
                {
                    x = 0.589560926,
                    y = 0.2385056764,
                    worldX = 110348,
                    worldY = 16928,
                    worldZ = 298999,
                    radius = 800,
                    zoneId = 3,
                    mapId = 63,
                    message = L:Get("TUTORIAL_2_DISC_3_MSG"),
                    required = false,
                    discovered = false,
                },
            }
        end,
        buildDialogues = function()
            return {}
        end,
    },
    [3] = {
        step = 3,
        icon = "black_hand",
        zoneId = 3,
        mapId = 63,
        worldX = 113396,
        worldY = 17372,
        worldZ = 299031,
        targetX = 0.6592507064,
        targetY = 0.2962924913,
        titleKey = "TUTORIAL_3_TITLE",
        descKey = "TUTORIAL_3_DESC",
        completionKey = "TUTORIAL_3_COMPLETION_MSG",
        sequentialDiscoveries = false,
        parchmentEnabled = true,
        parchmentMedium = "bloody_yellowed_paper",
        stealthMode = function()
            return Addon.Constants.STEALTH_MODE.DISABLED
        end,
        buildTargets = function()
            local L = Addon.Locale
            return {
                {
                    name = L:Get("TUTORIAL_3_TARGET_1_NAME"),
                    requiredCount = 1,
                    currentCount = 0,
                    optional = false,
                    isPlayer = false,
                    locationRequired = false,
                    zoneId = 3,
                    targetX = 0.6294734478,
                    targetY = 0.2389173359,
                    worldX = 115814,
                    worldZ = 299547,
                    areaCenterX = 0.6272053504,
                    areaCenterY = 0.2599106445,
                    areaRadius = 0.0235,
                    radius = 2350,
                    customMessage = L:Get("TUTORIAL_3_TARGET_1_MSG"),
                    customMessageInLocation = L:Get("TUTORIAL_3_TARGET_1_LOC_MSG"),
                },
                {
                    name = L:Get("TUTORIAL_3_TARGET_2_NAME"),
                    requiredCount = 1,
                    currentCount = 0,
                    optional = true,
                    isPlayer = false,
                    locationRequired = false,
                    targetX = 0.6890279651,
                    targetY = 0.3536676466,
                    areaCenterX = 0.6975937843,
                    areaCenterY = 0.3637615736,
                    areaRadius = 0.0235,
                    radius = 2350,
                    customMessage = L:Get("TUTORIAL_3_TARGET_2_MSG"),
                    customMessageInLocation = "",
                },
            }
        end,
        buildDiscoveries = function()
            return {}
        end,
        buildDialogues = function()
            return {}
        end,
    },
}

local function EnsureTutorialState(savedVars)
    if type(savedVars) ~= "table" then
        return {}
    end
    if type(savedVars.tutorialState) ~= "table" then
        savedVars.tutorialState = {}
    end
    return savedVars.tutorialState
end

function TutorialQuest:GetStepDefinition(step)
    return STEP_DEFINITIONS[tonumber(step)]
end

function TutorialQuest:BuildQuestRecordForStep(repo, step, newId)
    local def = self:GetStepDefinition(step)
    if not def or not repo then
        return nil
    end

    local L = Addon.Locale
    local roles = Addon.Constants.QUEST_ROLE
    local lifecycles = Addon.Constants.QUEST_LIFECYCLE
    local targets = def.buildTargets()
    local discoveries = def.buildDiscoveries()
    local dialogues = def.buildDialogues()

    local data = {
        lifecycle = lifecycles.RECEIVED,
        status = Addon.Constants.QUEST_STATUS.OFFERED,
        resolution = nil,
        senderDisplayName = "",
        senderCharacterName = L:Get("TUTORIAL_SENDER_NAME"),
        recipientAccount = "",
        recipientCharacterName = "",
        clue = "",
        completionMessage = L:Get(def.completionKey),
        discoveries = discoveries,
        dialogues = dialogues,
        sequentialDiscoveries = def.sequentialDiscoveries == true,
        mapId = def.mapId,
        zoneId = def.zoneId,
        mapName = L:Get("TUTORIAL_MAP_DAGGERFALL"),
        worldX = def.worldX,
        worldY = def.worldY,
        worldZ = def.worldZ,
        targetX = def.targetX,
        targetY = def.targetY,
        recommendHideMapAreas = def.recommendHideMapAreas ~= false,
        parchmentEnabled = def.parchmentEnabled == true,
        parchmentMedium = def.parchmentMedium,
        stealthMode = def.stealthMode(),
        icon = def.icon,
        isTutorial = true,
        tutorialStep = def.step,
    }

    local quest = repo:BuildQuestRecord(
        newId,
        L:Get(def.titleKey),
        L:Get(def.descKey),
        targets,
        data,
        roles.RECEIVED
    )
    quest.isTutorial = true
    quest.tutorialStep = def.step
    quest.createdAt = GetTimeStamp() or 0
    return quest
end

function TutorialQuest:SeedStep(repo, step, notify)
    if not repo or not repo.savedVars then
        return nil
    end
    local def = self:GetStepDefinition(step)
    if not def then
        return nil
    end

    local newId = repo.savedVars.nextId or 1
    repo.savedVars.nextId = newId + 1

    local quest = self:BuildQuestRecordForStep(repo, step, newId)
    if not quest then
        return nil
    end

    table.insert(repo.savedVars.quests, quest)
    if repo._questById then
        repo._questById[quest.id] = quest
    end

    if notify ~= false then
        repo:NotifyListeners("QUEST_CREATED", quest)
    end
    return quest
end

local function ClearTutorialQuests(repo, state)
    state.steps = nil
    local keptQuests = {}
    local hadActiveTutorial = false
    for _, q in ipairs(repo.savedVars.quests or {}) do
        if q.isTutorial == true then
            if repo.savedVars.activeQuestId == q.id then
                hadActiveTutorial = true
            end
            if repo._questById and q.id then
                repo._questById[q.id] = nil
            end
        else
            table.insert(keptQuests, q)
        end
    end
    repo.savedVars.quests = keptQuests
    if hadActiveTutorial or (repo.savedVars.activeQuestId and repo._questById and not repo._questById[repo.savedVars.activeQuestId]) then
        repo.savedVars.activeQuestId = nil
        return true
    end
    return false
end

function TutorialQuest:InitializeForRepository(repo)
    if not repo or not repo.savedVars then
        return
    end
    local state = EnsureTutorialState(repo.savedVars)
    local currentVersion = self.SHOWCASE_VERSION
    local needsReseed = (currentVersion and state.lastShowcaseVersion ~= currentVersion)
        or (not state.lastShowcaseVersion and not state.seeded)
    if needsReseed then
        ClearTutorialQuests(repo, state)
        for step = 1, self.TOTAL_STEPS do
            self:SeedStep(repo, step, false)
        end
        if currentVersion then
            state.lastShowcaseVersion = currentVersion
        end
        state.seeded = true
    end
end
