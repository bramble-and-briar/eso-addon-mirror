UndauntedAutoQueue = UndauntedAutoQueue or {}

local UAQ = UndauntedAutoQueue
local ADDON_NAME = "UndauntedAutoQueue"

local DEFAULTS = {
    difficulty = "normal",
    showDebug = false,
    window = {},
    pledgePrefixes = {
        "Pledge:",
        "Compromisso:",
    },
    queueHistory = {},
}

local DIFFICULTY_LABELS = {
    normal = "Normal",
    veteran = "Veteran",
}

local ACTIVITY_TYPES = {
    normal = LFG_ACTIVITY_DUNGEON,
    veteran = LFG_ACTIVITY_MASTER_DUNGEON,
}

local ROLE_LABELS = {
    [LFG_ROLE_TANK] = "Tank",
    [LFG_ROLE_HEAL] = "Healer",
    [LFG_ROLE_DPS] = "Damage",
}

local DEFAULT_ROLE_LABEL = "Damage"
local ACTIVITY_FINDER_SCENE_NAME = "groupMenuKeyboard"
local MODE_SYNC_DELAY_MS = 1200
local PLEDGE_REFRESH_DELAY_MS = 250
local MAX_PLEDGE_ROWS = 3
local MAX_HISTORY_ENTRIES = 50

local UI = {}

-- Keys are normalized dungeon names without the leading article.
local DUNGEON_ACTIVITY_IDS = {
    ["arx corinium"] = { normal = 8, veteran = 305 },
    ["bal sunnar"] = { normal = 613, veteran = 614 },
    ["banished cells i"] = { normal = 4, veteran = 20 },
    ["banished cells ii"] = { normal = 300, veteran = 301 },
    ["bedlam veil"] = { normal = 640, veteran = 641 },
    ["black drake villa"] = { normal = 591, veteran = 592 },
    ["black gem foundry"] = { normal = 1039, veteran = 1040 },
    ["blackheart haven"] = { normal = 15, veteran = 321 },
    ["blessed crucible"] = { normal = 14, veteran = 320 },
    ["bloodroot forge"] = { normal = 324, veteran = 325 },
    ["castle thorn"] = { normal = 509, veteran = 510 },
    ["cauldron"] = { normal = 593, veteran = 594 },
    ["city of ash i"] = { normal = 10, veteran = 310 },
    ["city of ash ii"] = { normal = 322, veteran = 267 },
    ["coral aerie"] = { normal = 599, veteran = 600 },
    ["cradle of shadows"] = { normal = 295, veteran = 296 },
    ["crypt of hearts i"] = { normal = 9, veteran = 261 },
    ["crypt of hearts ii"] = { normal = 317, veteran = 318 },
    ["darkshade caverns i"] = { normal = 5, veteran = 309 },
    ["darkshade caverns ii"] = { normal = 308, veteran = 21 },
    ["depths of malatar"] = { normal = 435, veteran = 436 },
    ["direfrost keep"] = { normal = 11, veteran = 319 },
    ["dread cellar"] = { normal = 597, veteran = 598 },
    ["earthen root enclave"] = { normal = 608, veteran = 609 },
    ["elden hollow i"] = { normal = 7, veteran = 23 },
    ["elden hollow ii"] = { normal = 303, veteran = 302 },
    ["exiled redoubt"] = { normal = 855, veteran = 856 },
    ["falkreath hold"] = { normal = 368, veteran = 369 },
    ["fang lair"] = { normal = 420, veteran = 421 },
    ["frostvault"] = { normal = 433, veteran = 434 },
    ["fungal grotto i"] = { normal = 2, veteran = 299 },
    ["fungal grotto ii"] = { normal = 18, veteran = 312 },
    ["graven deep"] = { normal = 610, veteran = 611 },
    ["icereach"] = { normal = 503, veteran = 504 },
    ["imperial city prison"] = { normal = 289, veteran = 268 },
    ["lair of maarselok"] = { normal = 496, veteran = 497 },
    ["lep seclusa"] = { normal = 857, veteran = 858 },
    ["march of sacrifices"] = { normal = 428, veteran = 429 },
    ["moon hunter keep"] = { normal = 426, veteran = 427 },
    ["moongrave fane"] = { normal = 494, veteran = 495 },
    ["naj-caldeesh"] = { normal = 1037, veteran = 1038 },
    ["oathsworn pit"] = { normal = 638, veteran = 639 },
    ["red petal bastion"] = { normal = 595, veteran = 596 },
    ["ruins of mazzatun"] = { normal = 293, veteran = 294 },
    ["scalecaller peak"] = { normal = 418, veteran = 419 },
    ["scrivener's hall"] = { normal = 615, veteran = 616 },
    ["selene's web"] = { normal = 16, veteran = 313 },
    ["shipwright's regret"] = { normal = 601, veteran = 602 },
    ["spindleclutch i"] = { normal = 3, veteran = 315 },
    ["spindleclutch ii"] = { normal = 316, veteran = 19 },
    ["stone garden"] = { normal = 507, veteran = 508 },
    ["tempest island"] = { normal = 13, veteran = 311 },
    ["unhallowed grave"] = { normal = 505, veteran = 506 },
    ["vaults of madness"] = { normal = 17, veteran = 314 },
    ["volenfell"] = { normal = 12, veteran = 304 },
    ["wayrest sewers i"] = { normal = 6, veteran = 306 },
    ["wayrest sewers ii"] = { normal = 22, veteran = 307 },
    ["white-gold tower"] = { normal = 288, veteran = 287 },
}

local function Chat(message)
    d("|c7fb7ff[Undaunted Auto Queue]|r " .. tostring(message))
end

local function Debug(message)
    if UAQ.savedVars and UAQ.savedVars.showDebug then
        Chat("|caaaaaa" .. tostring(message) .. "|r")
    end
end

local function Trim(value)
    return zo_strtrim(tostring(value or ""))
end

local function Normalize(value)
    value = zo_strlower(Trim(value))
    value = value:gsub("|c%x%x%x%x%x%x", "")
    value = value:gsub("|r", "")
    value = value:gsub("%s+", " ")
    return zo_strtrim(value)
end

local function NormalizeDungeonKey(value)
    value = Normalize(value)
    value = value:gsub(" 1$", " i")
    value = value:gsub(" 2$", " ii")
    return value
end

-- Quest names omit the article that the Activity Finder shows, as in "The Banished Cells I".
local function GetDungeonLookupKey(dungeonName)
    return (NormalizeDungeonKey(dungeonName):gsub("^the ", ""))
end

local function FormatDuration(seconds)
    local totalSeconds = math.floor((tonumber(seconds) or 0) + 0.5)
    if totalSeconds < 60 then
        return totalSeconds .. "s"
    end

    local totalMinutes = math.floor(totalSeconds / 60)
    if totalMinutes < 60 then
        return totalMinutes .. "m " .. (totalSeconds % 60) .. "s"
    end

    return math.floor(totalMinutes / 60) .. "h " .. (totalMinutes % 60) .. "m"
end

local function GetSelectedRoleLabel()
    return ROLE_LABELS[GetSelectedLFGRole()] or DEFAULT_ROLE_LABEL
end

local function NormalizeRoleLabel(roleLabel)
    if roleLabel == "Tank" or roleLabel == "Healer" then
        return roleLabel
    end

    return DEFAULT_ROLE_LABEL
end

local function NormalizeDifficultyKey(difficultyKey)
    return difficultyKey == "veteran" and "veteran" or "normal"
end

local function FindPledgePrefix(questName)
    local normalizedName = Normalize(questName)

    for _, prefix in ipairs(UAQ.savedVars.pledgePrefixes) do
        local normalizedPrefix = Normalize(prefix)
        if normalizedName:sub(1, #normalizedPrefix) == normalizedPrefix then
            return Trim(prefix)
        end
    end

    return nil
end

local function ExtractDungeonName(questName, prefix)
    local name = Trim(questName):sub(#prefix + 1)
    name = zo_strtrim(name):gsub("^%-", ""):gsub("^:", ""):gsub("%s+", " ")
    return zo_strtrim(name)
end

local function IsReturnTask(text)
    return Normalize(text):find("return to", 1, true) ~= nil
end

local function StepHasReturnTask(questIndex, stepIndex)
    local stepText, _, _, stepOverrideText = GetJournalQuestStepInfo(questIndex, stepIndex)
    if IsReturnTask(stepText) or IsReturnTask(stepOverrideText) then
        return true
    end

    for conditionIndex = 1, GetJournalQuestNumConditions(questIndex, stepIndex) do
        local conditionText, _, _, _, isComplete, _, isVisible = GetJournalQuestConditionInfo(questIndex, stepIndex, conditionIndex)
        if isVisible and not isComplete and IsReturnTask(conditionText) then
            return true
        end
    end

    return false
end

local function QuestHasReturnTask(questIndex)
    local _, _, activeStepText, _, activeStepOverrideText = GetJournalQuestInfo(questIndex)
    if IsReturnTask(activeStepText) or IsReturnTask(activeStepOverrideText) then
        return true
    end

    for stepIndex = QUEST_MAIN_STEP_INDEX, GetJournalQuestNumSteps(questIndex) do
        if StepHasReturnTask(questIndex, stepIndex) then
            return true
        end
    end

    return false
end

local function GetActivePledges()
    local pledges = {}

    for questIndex = 1, GetNumJournalQuests() do
        local questName, _, _, _, _, completed = GetJournalQuestInfo(questIndex)
        local prefix = not completed and FindPledgePrefix(questName)

        if prefix and not QuestHasReturnTask(questIndex) then
            table.insert(pledges, {
                questIndex = questIndex,
                questName = questName,
                dungeonName = ExtractDungeonName(questName, prefix),
            })
        end
    end

    return pledges
end

local function GetPledgeKey(pledge)
    return tostring(pledge.questIndex) .. ":" .. NormalizeDungeonKey(pledge.dungeonName)
end

local function GetPledgeDisplayName(pledge)
    return pledge.dungeonName ~= "" and pledge.dungeonName or pledge.questName
end

local function EnsurePledgeSelections(pledges)
    local activeKeys = {}
    for _, pledge in ipairs(pledges) do
        local key = GetPledgeKey(pledge)
        activeKeys[key] = true
        if UAQ.selectedPledges[key] == nil then
            UAQ.selectedPledges[key] = true
        end
    end

    for key in pairs(UAQ.selectedPledges) do
        if not activeKeys[key] then
            UAQ.selectedPledges[key] = nil
        end
    end
end

local function AreAllPledgesSelected(pledges)
    if #pledges == 0 then
        return false
    end

    for _, pledge in ipairs(pledges) do
        if not UAQ.selectedPledges[GetPledgeKey(pledge)] then
            return false
        end
    end

    return true
end

local function GetSelectedPledges(pledges)
    EnsurePledgeSelections(pledges)

    local selectedPledges = {}
    for _, pledge in ipairs(pledges) do
        if UAQ.selectedPledges[GetPledgeKey(pledge)] then
            table.insert(selectedPledges, pledge)
        end
    end

    return selectedPledges
end

local function TogglePledge(pledge)
    local key = GetPledgeKey(pledge)
    UAQ.selectedPledges[key] = not UAQ.selectedPledges[key]
end

local function SetAllPledgesSelected(pledges, selected)
    for _, pledge in ipairs(pledges) do
        UAQ.selectedPledges[GetPledgeKey(pledge)] = selected
    end
end

local function NewRoleCounts()
    return { Tank = 0, Healer = 0, Damage = 0 }
end

local function NewEmptyHistory(dungeonName)
    return {
        name = dungeonName,
        runs = 0,
        totalWaitSeconds = 0,
        averageWaitSeconds = 0,
        lastWaitSeconds = nil,
        lastRole = DEFAULT_ROLE_LABEL,
        roles = NewRoleCounts(),
        entries = {},
    }
end

local function NewDungeonHistory(dungeonName)
    return {
        name = dungeonName,
        modes = {
            normal = NewEmptyHistory(dungeonName),
            veteran = NewEmptyHistory(dungeonName),
        },
    }
end

local function AddWaitToTotals(history, waitSeconds, roleLabel)
    history.runs = (history.runs or 0) + 1
    history.totalWaitSeconds = (history.totalWaitSeconds or 0) + waitSeconds
    history.averageWaitSeconds = history.totalWaitSeconds / history.runs
    history.roles[roleLabel] = (history.roles[roleLabel] or 0) + 1
end

local function MigrateEntry(history, entry)
    local waitSeconds = tonumber(entry.waitedSeconds) or 0
    if waitSeconds <= 0 then
        return
    end

    local roleLabel = NormalizeRoleLabel(entry.role)
    AddWaitToTotals(history, waitSeconds, roleLabel)

    if not history.lastWaitSeconds then
        history.lastWaitSeconds = waitSeconds
        history.lastRole = roleLabel
    end

    table.insert(history.entries, {
        waitedSeconds = waitSeconds,
        role = roleLabel,
        difficulty = entry.difficulty,
        timestamp = entry.timestamp,
    })
end

-- Histories saved by early versions did not separate Normal from Veteran.
local function MigrateHistory(dungeonName, history)
    if history.modes then
        return history
    end

    local migrated = NewDungeonHistory(dungeonName)
    migrated.name = history.name or dungeonName

    if history.entries then
        for _, entry in ipairs(history.entries) do
            MigrateEntry(migrated.modes[NormalizeDifficultyKey(entry.difficulty)], entry)
        end
    elseif (history.runs or 0) > 0 then
        history.entries = {}
        history.roles = history.roles or NewRoleCounts()
        migrated.modes[NormalizeDifficultyKey(history.difficulty)] = history
    end

    return migrated
end

local function GetDungeonHistory(dungeonName)
    local key = NormalizeDungeonKey(dungeonName)
    local history = UAQ.savedVars.queueHistory[key]

    if history then
        history = MigrateHistory(dungeonName, history)
        UAQ.savedVars.queueHistory[key] = history
    end

    return history
end

local function GetModeHistory(dungeonName, difficultyKey)
    local history = GetDungeonHistory(dungeonName)
    return history and history.modes[NormalizeDifficultyKey(difficultyKey)]
end

local function EnsureModeHistory(dungeonName, difficultyKey)
    local history = GetDungeonHistory(dungeonName)
    if not history then
        history = NewDungeonHistory(dungeonName)
        UAQ.savedVars.queueHistory[NormalizeDungeonKey(dungeonName)] = history
    end

    local modeKey = NormalizeDifficultyKey(difficultyKey)
    local modeHistory = history.modes[modeKey] or NewEmptyHistory(dungeonName)
    modeHistory.roles = modeHistory.roles or NewRoleCounts()
    modeHistory.entries = modeHistory.entries or {}
    history.modes[modeKey] = modeHistory
    return modeHistory
end

local function RecordDungeonWait(dungeonName, waitSeconds, roleLabel, difficultyKey)
    local history = EnsureModeHistory(dungeonName, difficultyKey)
    AddWaitToTotals(history, waitSeconds, roleLabel)
    history.lastWaitSeconds = waitSeconds
    history.lastRole = roleLabel

    table.insert(history.entries, 1, {
        waitedSeconds = waitSeconds,
        role = roleLabel,
        difficulty = difficultyKey,
        timestamp = GetTimeStamp(),
    })

    while #history.entries > MAX_HISTORY_ENTRIES do
        table.remove(history.entries)
    end
end

local function BeginQueueAttempt(activities, difficultyKey)
    UAQ.pendingQueueHistory = {
        startedAt = GetFrameTimeMilliseconds(),
        role = GetSelectedRoleLabel(),
        difficulty = difficultyKey,
        activities = activities,
        joined = false,
    }
end

local function ClearQueueAttempt()
    UAQ.pendingQueueHistory = nil
end

local function FindMatchedDungeonName(activities, activityId)
    for _, activity in ipairs(activities) do
        if activity.id == activityId then
            return activity.name
        end
    end

    return #activities == 1 and activities[1].name or nil
end

local function RecordQueueAttempt(activityId)
    local pending = UAQ.pendingQueueHistory
    if not pending then
        return
    end

    ClearQueueAttempt()

    local waitSeconds = (GetFrameTimeMilliseconds() - pending.startedAt) / 1000
    if waitSeconds <= 0 then
        return
    end

    local dungeonName = FindMatchedDungeonName(pending.activities, activityId)
    if not dungeonName then
        Debug("Skipped queue history because the matched dungeon could not be identified. ActivityId: " .. tostring(activityId))
        return
    end

    RecordDungeonWait(dungeonName, waitSeconds, pending.role, pending.difficulty)
end

local function FindActivityIdInGame(lookupKey, difficultyKey)
    local activityType = ACTIVITY_TYPES[difficultyKey]

    for index = 1, GetNumActivitiesByType(activityType) do
        local activityId = GetActivityIdByTypeAndIndex(activityType, index)
        local activityName = zo_strformat("<<1>>", GetActivityName(activityId))
        if GetDungeonLookupKey(activityName) == lookupKey then
            return activityId
        end
    end

    return nil
end

local function FindActivityForDungeon(dungeonName, difficultyKey)
    local lookupKey = GetDungeonLookupKey(dungeonName)
    local knownIds = DUNGEON_ACTIVITY_IDS[lookupKey]
    local activityId = knownIds and knownIds[difficultyKey] or FindActivityIdInGame(lookupKey, difficultyKey)

    if not activityId then
        return nil
    end

    Debug("Found " .. dungeonName .. " with activity id " .. activityId)
    return { id = activityId, name = dungeonName }
end

local function IsQueued()
    local status = GetActivityFinderStatus()
    return status == ACTIVITY_FINDER_STATUS_QUEUED or status == ACTIVITY_FINDER_STATUS_READY_CHECK
end

local function FormatCheckLabel(checked, text)
    return (checked and "[x] " or "[ ] ") .. text
end

local function RefreshPledgeList(queued)
    local pledges = GetActivePledges()
    UI.currentPledges = pledges
    EnsurePledgeSelections(pledges)

    local hasPledges = #pledges > 0
    UI.noPledgeLabel:SetHidden(hasPledges)
    UI.allPledgeButton:SetHidden(not hasPledges)
    UI.allPledgeButton:SetText(FormatCheckLabel(AreAllPledgesSelected(pledges), "All"))
    UI.allPledgeButton:SetEnabled(hasPledges and not queued)
    UI.allPledgeButton:SetAlpha((hasPledges and not queued) and 1 or 0.55)

    for index, button in ipairs(UI.pledgeButtons) do
        local pledge = pledges[index]
        button:SetHidden(pledge == nil)

        if pledge then
            button:SetText(FormatCheckLabel(UAQ.selectedPledges[GetPledgeKey(pledge)], GetPledgeDisplayName(pledge)))
            button:SetEnabled(not queued)
            button:SetAlpha(queued and 0.55 or 1)
        end
    end
end

local function RefreshModeButton(button, selected, queued)
    local fontAlpha = queued and 0.55 or 1

    button:SetEnabled(not queued)
    button:SetState(selected and BSTATE_PRESSED or BSTATE_NORMAL)
    button:SetPressedFontColor(0.55, 0.88, 1, fontAlpha)

    if selected then
        button:SetNormalFontColor(0.55, 0.88, 1, fontAlpha)
        button:SetMouseOverFontColor(0.7, 0.95, 1, fontAlpha)
        button:SetAlpha(queued and 0.5 or 1)
    else
        button:SetNormalFontColor(0.78, 0.78, 0.72, fontAlpha)
        button:SetMouseOverFontColor(1, 1, 1, fontAlpha)
        button:SetAlpha(queued and 0.5 or 0.72)
    end
end

local function RefreshPanel()
    if UI.root:IsHidden() then
        return
    end

    local queued = IsQueued()
    local difficultyKey = UAQ.savedVars.difficulty

    UI.queueButton:SetText(queued and "Stop Queue" or "Start Queue")
    RefreshModeButton(UI.normalButton, difficultyKey == "normal", queued)
    RefreshModeButton(UI.veteranButton, difficultyKey == "veteran", queued)
    RefreshPledgeList(queued)
end

local function ShowPledgeTooltip(control, pledge)
    if not pledge then
        return
    end

    local difficultyKey = UAQ.savedVars.difficulty
    local dungeonName = GetPledgeDisplayName(pledge)
    local history = GetModeHistory(dungeonName, difficultyKey)
    local hasHistory = history ~= nil and (history.runs or 0) > 0
    local roles = hasHistory and history.roles or NewRoleCounts()

    InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4)
    InformationTooltip:AddLine(dungeonName)
    InformationTooltip:AddLine("Mode: " .. DIFFICULTY_LABELS[difficultyKey])
    ZO_Tooltip_AddDivider(InformationTooltip)

    if hasHistory then
        InformationTooltip:AddLine("Average wait: " .. FormatDuration(history.averageWaitSeconds))
        if history.lastWaitSeconds then
            InformationTooltip:AddLine("Last wait: " .. FormatDuration(history.lastWaitSeconds))
        end
        InformationTooltip:AddLine("Last role: " .. NormalizeRoleLabel(history.lastRole))
    else
        InformationTooltip:AddLine("Average wait: No history yet")
        InformationTooltip:AddLine("Last role: No history yet")
    end

    ZO_Tooltip_AddDivider(InformationTooltip)
    InformationTooltip:AddLine("Tank (" .. (roles.Tank or 0) .. ")")
    InformationTooltip:AddLine("Healer (" .. (roles.Healer or 0) .. ")")
    InformationTooltip:AddLine("Damage (" .. (roles.Damage or 0) .. ")")
end

local function CreateBackdrop(name, parent)
    local backdrop = WINDOW_MANAGER:CreateControl(name, parent, CT_BACKDROP)
    backdrop:SetAnchorFill(parent)
    backdrop:SetEdgeTexture(nil, 1, 1, 1)
    return backdrop
end

local function CreateLabel(name, parent, text, font, width, height)
    local label = WINDOW_MANAGER:CreateControl(name, parent, CT_LABEL)
    label:SetDimensions(width, height)
    label:SetFont(font)
    label:SetText(text)
    return label
end

local function CreateButton(name, parent, text, width, height)
    local button = WINDOW_MANAGER:CreateControl(name, parent, CT_BUTTON)
    button:SetDimensions(width, height)
    button:SetFont("ZoFontGameSmall")
    button:SetText(text)
    button:SetNormalFontColor(0.92, 0.92, 0.84, 1)
    button:SetMouseOverFontColor(1, 1, 1, 1)
    button:SetPressedFontColor(0.7, 0.9, 1, 1)
    return button
end

local function CreateAlert()
    local alertRoot = WINDOW_MANAGER:CreateTopLevelWindow("UndauntedAutoQueueAlert")
    alertRoot:SetDimensions(392, 122)
    alertRoot:SetAnchor(CENTER, GuiRoot, CENTER, 0, -40)
    alertRoot:SetMouseEnabled(true)
    alertRoot:SetDrawLayer(DL_OVERLAY)
    UI.alertRoot = alertRoot

    local backdrop = CreateBackdrop("UndauntedAutoQueueAlertBackdrop", alertRoot)
    backdrop:SetCenterColor(0.03, 0.04, 0.05, 0.94)
    backdrop:SetEdgeColor(0.48, 0.56, 0.6, 1)

    local title = CreateLabel("UndauntedAutoQueueAlertTitle", alertRoot, "Undaunted Auto Queue", "ZoFontWinH5", 376, 24)
    title:SetAnchor(TOPLEFT, alertRoot, TOPLEFT, 8, 8)
    title:SetColor(0.72, 0.9, 1, 1)

    local text = CreateLabel("UndauntedAutoQueueAlertText", alertRoot, "", "ZoFontGame", 376, 42)
    text:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 8)
    text:SetColor(0.92, 0.92, 0.84, 1)
    text:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    UI.alertText = text

    local okButton = CreateButton("UndauntedAutoQueueAlertOK", alertRoot, "OK", 96, 28)
    okButton:SetAnchor(BOTTOM, alertRoot, BOTTOM, 0, -10)
    okButton:SetHandler("OnClicked", function()
        alertRoot:SetHidden(true)
    end)
end

local function ShowAlert(message)
    if not UI.alertRoot then
        CreateAlert()
    end

    UI.alertText:SetText(message)
    UI.alertRoot:SetHidden(false)
    Chat(message)
end

local function FindActivitiesForPledges(pledges, difficultyKey)
    local activities = {}

    for _, pledge in ipairs(pledges) do
        local activity = FindActivityForDungeon(pledge.dungeonName, difficultyKey)
        if activity then
            table.insert(activities, activity)
        else
            Chat("Could not find \"" .. pledge.dungeonName .. "\" in the Activity Finder.")
        end
    end

    return activities
end

local function StartQueue(activities, difficultyKey)
    BeginQueueAttempt(activities, difficultyKey)
    ClearActivityFinderSearch()

    for _, activity in ipairs(activities) do
        AddActivityFinderSpecificSearchEntry(activity.id)
    end

    local result = StartActivityFinderSearch()
    if result ~= ACTIVITY_QUEUE_RESULT_SUCCESS then
        ClearQueueAttempt()
        ZO_AlertEvent(EVENT_ACTIVITY_QUEUE_RESULT, result)
        Chat("The queue could not be started. " .. GetString("SI_ACTIVITYQUEUERESULT", result))
        return
    end

    Chat("Queue started for " .. #activities .. " " .. DIFFICULTY_LABELS[difficultyKey] .. " pledge dungeon(s).")
end

function UAQ.QueueActivePledges()
    if IsQueued() then
        UAQ.StopQueue()
        return
    end

    local activePledges = GetActivePledges()
    if #activePledges == 0 then
        ShowAlert("No active Undaunted Pledges were found.")
        return
    end

    local pledges = GetSelectedPledges(activePledges)
    if #pledges == 0 then
        ShowAlert("Select at least one pledge before starting the queue.")
        return
    end

    local difficultyKey = UAQ.savedVars.difficulty
    local activities = FindActivitiesForPledges(pledges, difficultyKey)
    if #activities == 0 then
        Chat("No pledge could be queued automatically. Open Dungeon Finder > Specific Dungeons to queue manually.")
        return
    end

    StartQueue(activities, difficultyKey)
    RefreshPanel()
end

function UAQ.StopQueue()
    if not IsQueued() then
        Chat("Not queued.")
        return
    end

    if GetActivityFinderStatus() ~= ACTIVITY_FINDER_STATUS_QUEUED or not IsUnitSoloOrGroupLeader("player") then
        Chat("The queue cannot be stopped now. Only the group leader can leave it, and never during a ready check.")
        return
    end

    ZO_Dialogs_ShowDialog("LFG_LEAVE_QUEUE_CONFIRMATION")
end

local function SyncDifficultyFromGame()
    local isVeteran = ZO_ConvertToIsVeteranDifficulty(ZO_GetEffectiveDungeonDifficulty())
    local gameDifficultyKey = isVeteran and "veteran" or "normal"

    if gameDifficultyKey ~= UAQ.savedVars.difficulty then
        UAQ.savedVars.difficulty = gameDifficultyKey
        RefreshPanel()
    end
end

local function SetDifficulty(difficultyKey)
    if IsQueued() then
        Chat("Leave the queue before changing dungeon mode.")
        RefreshPanel()
        return
    end

    UAQ.savedVars.difficulty = difficultyKey
    SetVeteranDifficulty(difficultyKey == "veteran")
    RefreshPanel()

    -- The game can refuse the change without raising an event.
    zo_callLater(SyncDifficultyFromGame, MODE_SYNC_DELAY_MS)
end

local function SaveWindowPosition()
    UAQ.savedVars.window.x = UI.root:GetLeft()
    UAQ.savedVars.window.y = UI.root:GetTop()
end

local function RestoreWindowPosition()
    local position = UAQ.savedVars.window
    UI.root:ClearAnchors()

    if position.x and position.y then
        UI.root:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, position.x, position.y)
    else
        UI.root:SetAnchor(TOPRIGHT, GuiRoot, TOPRIGHT, -82, 88)
    end
end

local function HideTooltip()
    ClearTooltip(InformationTooltip)
end

local function CreateTitle(root)
    local title = CreateLabel("UndauntedAutoQueueTitle", root, "Undaunted Auto Queue", "ZoFontWinH5", 414, 24)
    title:SetAnchor(TOPLEFT, root, TOPLEFT, 8, 4)
    title:SetColor(0.72, 0.9, 1, 1)
    title:SetMouseEnabled(true)
    title:SetHandler("OnMouseDown", function()
        root:StartMoving()
    end)
    title:SetHandler("OnMouseUp", function()
        root:StopMovingOrResizing()
        SaveWindowPosition()
    end)
    title:SetHandler("OnMouseEnter", function(control)
        InitializeTooltip(InformationTooltip, control, BOTTOM, 0, -4)
        SetTooltipText(InformationTooltip, "Drag to reposition")
    end)
    title:SetHandler("OnMouseExit", HideTooltip)
    return title
end

local function CreatePledgeButton(name, root, previousControl, offsetY)
    local button = CreateButton(name, root, "", 414, 20)
    button:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    button:SetAnchor(TOPLEFT, previousControl, BOTTOMLEFT, 0, offsetY)
    return button
end

local function CreatePledgeList(root, title)
    UI.noPledgeLabel = CreateLabel("UndauntedAutoQueueNoPledgeLabel", root, "No pledge available", "ZoFontGameSmall", 414, 24)
    UI.noPledgeLabel:SetAnchor(TOPLEFT, title, BOTTOMLEFT, 0, 12)
    UI.noPledgeLabel:SetColor(0.92, 0.92, 0.84, 0.8)

    UI.currentPledges = {}
    UI.allPledgeButton = CreatePledgeButton("UndauntedAutoQueuePledgeAll", root, title, 4)
    UI.allPledgeButton:SetHandler("OnClicked", function()
        SetAllPledgesSelected(UI.currentPledges, not AreAllPledgesSelected(UI.currentPledges))
        RefreshPanel()
    end)

    UI.pledgeButtons = {}
    for index = 1, MAX_PLEDGE_ROWS do
        local previousControl = UI.pledgeButtons[index - 1] or UI.allPledgeButton
        local button = CreatePledgeButton("UndauntedAutoQueuePledge" .. index, root, previousControl, 0)
        button:SetHandler("OnClicked", function()
            local pledge = UI.currentPledges[index]
            if pledge then
                TogglePledge(pledge)
                RefreshPanel()
            end
        end)
        button:SetHandler("OnMouseEnter", function(control)
            ShowPledgeTooltip(control, UI.currentPledges[index])
        end)
        button:SetHandler("OnMouseExit", HideTooltip)
        UI.pledgeButtons[index] = button
    end
end

local function CreateQueueControls(root)
    local modeLabel = CreateLabel("UndauntedAutoQueueModeLabel", root, "Dungeon Mode:", "ZoFontGameSmall", 104, 28)
    modeLabel:SetAnchor(BOTTOMLEFT, root, BOTTOMLEFT, 8, -10)
    modeLabel:SetColor(0.86, 0.84, 0.66, 1)

    UI.normalButton = CreateButton("UndauntedAutoQueueNormal", root, DIFFICULTY_LABELS.normal, 68, 28)
    UI.normalButton:SetAnchor(LEFT, modeLabel, RIGHT, 4, 0)
    UI.normalButton:SetHandler("OnClicked", function()
        SetDifficulty("normal")
    end)

    UI.veteranButton = CreateButton("UndauntedAutoQueueVeteran", root, DIFFICULTY_LABELS.veteran, 68, 28)
    UI.veteranButton:SetAnchor(LEFT, UI.normalButton, RIGHT, 6, 0)
    UI.veteranButton:SetHandler("OnClicked", function()
        SetDifficulty("veteran")
    end)

    UI.queueButton = CreateButton("UndauntedAutoQueueStart", root, "Start Queue", 116, 28)
    UI.queueButton:SetAnchor(LEFT, UI.veteranButton, RIGHT, 8, 0)
    UI.queueButton:SetHandler("OnClicked", function()
        UAQ.QueueActivePledges()
    end)
end

local function CreateUI()
    local root = WINDOW_MANAGER:CreateTopLevelWindow("UndauntedAutoQueueRoot")
    UI.root = root
    root:SetDimensions(430, 166)
    root:SetHidden(true)
    root:SetMouseEnabled(true)
    root:SetMovable(true)
    root:SetClampedToScreen(true)
    RestoreWindowPosition()

    local backdrop = CreateBackdrop("UndauntedAutoQueueBackdrop", root)
    backdrop:SetCenterColor(0.03, 0.04, 0.05, 0.82)
    backdrop:SetEdgeColor(0.25, 0.31, 0.34, 0.9)

    CreatePledgeList(root, CreateTitle(root))
    CreateQueueControls(root)
end

local function RegisterEvents(events, callback)
    for _, eventId in ipairs(events) do
        EVENT_MANAGER:RegisterForEvent(ADDON_NAME, eventId, callback)
    end
end

local function RegisterDifficultyUpdates()
    RegisterEvents({
        EVENT_PLAYER_ACTIVATED,
        EVENT_VETERAN_DIFFICULTY_CHANGED,
        EVENT_GROUP_VETERAN_DIFFICULTY_CHANGED,
        EVENT_GROUP_MEMBER_JOINED,
        EVENT_GROUP_MEMBER_LEFT,
    }, SyncDifficultyFromGame)
end

local function OnActivityFinderStatusUpdate(_, status)
    local pending = UAQ.pendingQueueHistory

    if pending and status == ACTIVITY_FINDER_STATUS_QUEUED then
        pending.joined = true
    elseif pending and pending.joined and status == ACTIVITY_FINDER_STATUS_NONE then
        ClearQueueAttempt()
        Chat("Queue stopped.")
    end

    RefreshPanel()
end

local function OnActivityQueueResult(_, result)
    if result ~= ACTIVITY_QUEUE_RESULT_SUCCESS then
        ClearQueueAttempt()
    end
end

local function OnReadyCheckUpdated()
    if HasLFGReadyCheckNotification() then
        RecordQueueAttempt(GetCurrentLFGActivityId())
    end
end

local function RegisterQueueUpdates()
    RegisterEvents({ EVENT_ACTIVITY_FINDER_STATUS_UPDATE }, OnActivityFinderStatusUpdate)
    RegisterEvents({ EVENT_ACTIVITY_QUEUE_RESULT }, OnActivityQueueResult)
    RegisterEvents({ EVENT_GROUPING_TOOLS_READY_CHECK_UPDATED }, OnReadyCheckUpdated)
    RegisterEvents({ EVENT_GROUPING_TOOLS_READY_CHECK_CANCELLED }, ClearQueueAttempt)
end

local function RefreshPanelSoon()
    if UI.root:IsHidden() then
        return
    end

    local updateName = ADDON_NAME .. "PledgeRefresh"
    EVENT_MANAGER:UnregisterForUpdate(updateName)
    EVENT_MANAGER:RegisterForUpdate(updateName, PLEDGE_REFRESH_DELAY_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(updateName)
        RefreshPanel()
    end)
end

local function RegisterPledgeUpdates()
    RegisterEvents({
        EVENT_QUEST_ADDED,
        EVENT_QUEST_ADVANCED,
        EVENT_QUEST_COMPLETE,
        EVENT_QUEST_CONDITION_COUNTER_CHANGED,
        EVENT_QUEST_REMOVED,
    }, RefreshPanelSoon)
end

local function RegisterSceneUpdates()
    local scene = SCENE_MANAGER:GetScene(ACTIVITY_FINDER_SCENE_NAME)
    scene:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_SHOWN then
            SyncDifficultyFromGame()
            UI.root:SetHidden(false)
            RefreshPanel()
        elseif newState == SCENE_HIDING then
            UI.root:SetHidden(true)
        end
    end)
end

local function SlashCommand(args)
    local command = Normalize(args)

    if command == "clearhistory" then
        UAQ.savedVars.queueHistory = {}
        ClearQueueAttempt()
        Chat("Queue history and stats cleared.")
    elseif command == "debug" then
        UAQ.savedVars.showDebug = not UAQ.savedVars.showDebug
        Chat("Debug " .. (UAQ.savedVars.showDebug and "enabled." or "disabled."))
    else
        Chat("Commands: /uaq clearhistory, /uaq debug")
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then
        return
    end

    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    UAQ.savedVars = ZO_SavedVars:NewAccountWide("UndauntedAutoQueueSavedVariables", 1, nil, DEFAULTS)
    UAQ.selectedPledges = {}
    SLASH_COMMANDS["/uaq"] = SlashCommand

    CreateUI()
    RegisterDifficultyUpdates()
    RegisterQueueUpdates()
    RegisterPledgeUpdates()
    RegisterSceneUpdates()

    Chat("Loaded. Open Guild & Activity Finder to use the queue controls.")
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
