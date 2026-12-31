local addonName = "CorpseLootEmote"
local autoLootDurationMs = 3000
local emotes = {}
local activeIndex
local idleIndex
local crouchIndex
local dustOffIndex
local wasSwimming = false
local swimExitTime
local fireSitEmotes = {}
local fireWarmHandsIndex
local fireTarget
local cachedFireAction, cachedFireName, cachedFireMatch
local fireLookSince
local firePhase
local firePhaseEndsAt
local fireWarmDurationMs = 20000
local fireSitDurationMs = 40000
local fireWaitMs = 5000
local firePinType = "CorpseLootEmoteCookingFire"
local firePinId
local firePinMergeDistance = 0.002
local firePinResult = "no fire recorded this session"
local pendingProvisioningPin = false
local idleUpdateName = addonName .. "CharacterIdle"
local readinessCommands = {"brushoff", "preen", "stretch", "armscrossed", "handsonhips"}
local readinessSequence = {}
local shiveringColdIndex
local snowReadiness = false
local contractGestureRevision = 0
local readinessPosition = 1
local lastReadinessEmote
local readinessDue
local readinessPoses = {}
local readinessPoseHoldMs = 10000
local needsFirstReadinessEmote = true
local readinessIntervalMs = 15000
local resourceCheckAt = 0
local resourceEmoteDue = 0
local breathlessPlayed = false
local sneakStillSince
local crouchStartedAt
local settings
local dialogueCameraBefore
local dialogueCameraRevision = 0
local dialogueCameraUpdate = addonName .. "DialogueCamera"
local dialogueEndPending = false
local dialogueCameraInactiveSince
local dialogueCameraAvailable = false
local dialogueCameraReported = false
local dialogueFreeAvailable = false
local dialogueFreeApplied = false
local dialogueFreeReported = false
local dialogueGestures = {}
local dialogueGesturePosition = 1
local dialogueInputList
local dialogueInputOriginal, dialogueInputWrapper
local dialogueLastDpadDirection = 0
local dialogueDpadPressCount = 0
local dialogueInputMethods = {"GetXY", "GetX", "GetY"}
local dialogueGestureRevision = 0
local dialogueGestureHooked = false
local dialogueGreetingIndex
local dialogueGestureNpc
local dialogueGestureUpdate = addonName .. "OccasionalDialogueGesture"
local dialogueGestureDue
local dialogueInactiveSince
local dialogueLastBody
local dialogueLastChoiceAt
local dialogueGreetingSent = false
local dialogueDistanceBefore
local dialogueDistanceApplied
local dialogueDistanceAttempted = false
local tavernSession
local tavernRevision = 0
local tavernReview = {}
local tavernSlotChanges = {}
local tavernResult = "no shop visit recorded"
local mode
local revision = 0
local pendingMode
local lootSession = 0
local corpseInteractionRevision = 0
local recognisedLootReceipts = 0
local openedLootKind
local receivedLootKind
local recentLootKind, recentLootClosedAt
local lootEmoteStatus = "no loot event seen"
local lastCorpsePrompt
local lastCorpsePromptAt
local corpsePromptWindowMs = 1500
local deadName, deadAt
local sheathCheckIntervalMs = 200
local sheathCheckLimit = 30
local sheathRetryIntervalMs = 600
local reportedSheatheFailure = false

local function IsPvP()
    if (type(IsPlayerInAvAWorld) == "function" and IsPlayerInAvAWorld())
        or (type(IsActiveWorldBattleground) == "function" and IsActiveWorldBattleground()) then
        return true
    end
    local duel = type(GetDuelInfo) == "function" and GetDuelInfo()
    return duel and (duel == DUEL_STATE_COUNTDOWN or duel == DUEL_STATE_DUELING)
end

local function IsConversationActive()
    return type(GetInteractionType) == "function" and INTERACTION_CONVERSATION ~= nil
        and GetInteractionType() == INTERACTION_CONVERSATION
end

local function PollDialogueDpad()
    if not settings.dialogueDpadDirect or not dialogueFreeApplied or not IsConversationActive()
        or not dialogueInputList then
        dialogueLastDpadDirection = 0
        return
    end
    local input = DIRECTIONAL_INPUT
    local vertical
    if type(input.GetY) == "function" then
        vertical = input:GetY(ZO_DI_DPAD)
    elseif type(input.GetXY) == "function" then
        local _
        _, vertical = input:GetXY(ZO_DI_DPAD)
    end
    vertical = tonumber(vertical) or 0
    local direction = vertical > 0.5 and -1 or (vertical < -0.5 and 1 or 0)
    if direction ~= 0 and direction ~= dialogueLastDpadDirection then
        dialogueDpadPressCount = dialogueDpadPressCount + 1
        if direction < 0 and type(dialogueInputList.MovePrevious) == "function" then
            dialogueInputList:MovePrevious()
        elseif direction > 0 and type(dialogueInputList.MoveNext) == "function" then
            dialogueInputList:MoveNext()
        end
    end
    dialogueLastDpadDirection = direction
end

local function MaskDialogueListInput(original)
    return function(input, ...)
        local sources = {}
        local filtered = false
        for index = 1, select("#", ...) do
            local source = select(index, ...)
            if source == ZO_DI_LEFT_STICK or source == ZO_DI_DPAD then
                filtered = true
            else
                sources[#sources + 1] = source
            end
        end
        if not filtered then
            return original(input, ...)
        end
        if #sources == 0 then
            return 0, 0
        end
        return original(input, unpack(sources))
    end
end

local function UninstallDialogueDpadNavigation()
    if dialogueInputList and dialogueInputList.UpdateDirectionalInput == dialogueInputWrapper then
        dialogueInputList.UpdateDirectionalInput = dialogueInputOriginal
    end
    dialogueInputList, dialogueInputOriginal, dialogueInputWrapper = nil, nil, nil
    dialogueLastDpadDirection = 0
end

local function InstallDialogueDpadNavigation()
    if IsPvP() then
        return false
    end
    local list = GAMEPAD_INTERACTION and GAMEPAD_INTERACTION.itemList
    local input = DIRECTIONAL_INPUT
    if type(list) ~= "table" or type(list.UpdateDirectionalInput) ~= "function"
        or type(input) ~= "table" or ZO_DI_LEFT_STICK == nil or ZO_DI_DPAD == nil
        or (type(input.GetXY) ~= "function" and type(input.GetX) ~= "function"
            and type(input.GetY) ~= "function") then
        return false
    end
    if dialogueInputList == list then
        return true
    end

    UninstallDialogueDpadNavigation()
    local update = list.UpdateDirectionalInput
    dialogueInputOriginal = rawget(list, "UpdateDirectionalInput")
    dialogueInputWrapper = function(self, ...)
        if not settings.dialogueDpadDirect or not settings.dialogueCamera or not settings.dialogueFreeLook
            or not dialogueFreeApplied or not IsConversationActive() then
            return update(self, ...)
        end

        -- Filter the inputs read by this list only, then restore the shared reader.
        local ownMethods, wrapped = {}, {}
        for _, method in ipairs(dialogueInputMethods) do
            if type(input[method]) == "function" then
                ownMethods[method] = rawget(input, method)
                wrapped[#wrapped + 1] = method
                input[method] = MaskDialogueListInput(input[method])
            end
        end
        local success, result = pcall(update, self, ...)
        for _, method in ipairs(wrapped) do
            input[method] = ownMethods[method]
        end
        if not success then
            error(result, 0)
        end
        return result
    end
    list.UpdateDirectionalInput = dialogueInputWrapper
    dialogueInputList = list
    return true
end

local function ReleaseDialogueFreeLook(restoreDuringConversation)
    UninstallDialogueDpadNavigation()
    if restoreDuringConversation and dialogueFreeApplied and IsConversationActive() then
        pcall(SetGameCameraUIMode, true)
    end
    dialogueFreeApplied = false
end

local function AllowDialogueFreeLook()
    if not settings.dialogueFreeLook or not dialogueFreeAvailable then
        return
    end
    if dialogueFreeApplied and type(IsGameCameraUIModeActive) == "function"
        and not IsGameCameraUIModeActive() then
        return
    end
    local ok, result = pcall(SetGameCameraUIMode, false)
    if ok and result ~= false then
        dialogueFreeApplied = true
    elseif not dialogueFreeReported then
        dialogueFreeReported = true
        d("Corpse Loot Emote: ESO blocked free look during dialogue.")
    end
end

local function RestoreDialogueDistance()
    if dialogueDistanceBefore and dialogueDistanceApplied then
        local live = tonumber(GetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE))
        if live and math.abs(live - dialogueDistanceApplied) < 0.001 then
            pcall(SetSetting, SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE, dialogueDistanceBefore)
        end
    end
    dialogueDistanceBefore, dialogueDistanceApplied = nil, nil
    dialogueDistanceAttempted = false
end

local function ApplyDialogueDistance()
    if dialogueDistanceAttempted or settings.dialogueZoom <= 100 then
        return
    end
    dialogueDistanceAttempted = true
    if type(GetSetting) ~= "function" or type(SetSetting) ~= "function"
        or SETTING_TYPE_CAMERA == nil or CAMERA_SETTING_DISTANCE == nil then
        return
    end

    local original = GetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE)
    local distance = tonumber(original)
    if not distance or distance <= 0 then
        return
    end
    local target = distance * settings.dialogueZoom / 100
    local ok, result = pcall(SetSetting, SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE, tostring(target))
    if ok and result ~= false then
        dialogueDistanceBefore = original
        dialogueDistanceApplied = tonumber(GetSetting(SETTING_TYPE_CAMERA, CAMERA_SETTING_DISTANCE))
    end
end

local function ReturnToGameplayCamera()
    if not dialogueFreeAvailable or type(GetInteractionType) ~= "function" or INTERACTION_NONE == nil
        or GetInteractionType() ~= INTERACTION_NONE then
        return
    end

    local currentDialogue = dialogueCameraRevision
    zo_callLater(function()
        if dialogueCameraRevision ~= currentDialogue or GetInteractionType() ~= INTERACTION_NONE then
            return
        end
        -- Leave unrelated UI scenes in control of their own camera.
        if SCENE_MANAGER and type(SCENE_MANAGER.GetCurrentScene) == "function" then
            local scene = SCENE_MANAGER:GetCurrentScene()
            if not scene or (scene:GetName() ~= "hud" and scene:GetName() ~= "hudui") then
                return
            end
        end
        pcall(SetGameCameraUIMode, false)
    end, 150)
end

local function RestoreDialogueCamera(restoreDuringConversation, forceGameplayReset)
    local usedFreeLook = dialogueFreeApplied
    dialogueCameraRevision = dialogueCameraRevision + 1
    dialogueEndPending = false
    dialogueCameraInactiveSince = nil
    EVENT_MANAGER:UnregisterForUpdate(dialogueCameraUpdate)
    ReleaseDialogueFreeLook(restoreDuringConversation)
    RestoreDialogueDistance()
    if dialogueCameraBefore ~= nil then
        local previous = dialogueCameraBefore
        dialogueCameraBefore = nil
        if not IsInteractionUsingInteractCamera() then
            pcall(SetInteractionUsingInteractCamera, previous)
        end
    end
    if usedFreeLook or forceGameplayReset then
        ReturnToGameplayCamera()
    end
end

local function DisableDialogueCloseup()
    if not IsInteractionUsingInteractCamera() then
        return true
    end
    local ok, result = pcall(SetInteractionUsingInteractCamera, false)
    if ok and result ~= false then
        return true
    end

    RestoreDialogueCamera()
    if not dialogueCameraReported then
        dialogueCameraReported = true
        d("Corpse Loot Emote: ESO blocked the dialogue camera change.")
    end
    return false
end

local function WatchDialogueCamera()
    if IsPvP() then
        RestoreDialogueCamera(true)
        return
    end
    if not IsConversationActive() and type(GetInteractionType) == "function"
        and INTERACTION_CONVERSATION ~= nil then
        local now = GetFrameTimeMilliseconds()
        dialogueCameraInactiveSince = dialogueCameraInactiveSince or now
        if dialogueEndPending or now - dialogueCameraInactiveSince >= 350 then
            RestoreDialogueCamera()
        end
        return
    end

    dialogueCameraInactiveSince = nil
    PollDialogueDpad()
    if IsInteractionUsingInteractCamera() and DisableDialogueCloseup() then
        AllowDialogueFreeLook()
    elseif dialogueFreeApplied and type(IsGameCameraUIModeActive) == "function"
        and IsGameCameraUIModeActive() then
        AllowDialogueFreeLook()
    end
end

local function KeepDialogueCamera()
    if not settings.dialogueCamera or IsPvP() then
        return
    end
    if dialogueCameraBefore == nil then
        dialogueCameraBefore = IsInteractionUsingInteractCamera()
        EVENT_MANAGER:RegisterForUpdate(dialogueCameraUpdate, 35, WatchDialogueCamera)
    end

    dialogueEndPending = false
    dialogueCameraInactiveSince = nil
    dialogueCameraRevision = dialogueCameraRevision + 1
    local currentDialogue = dialogueCameraRevision
    if DisableDialogueCloseup() then
        AllowDialogueFreeLook()
        if settings.dialogueDpadDirect and dialogueFreeApplied then
            InstallDialogueDpadNavigation()
        end
        ApplyDialogueDistance()
        -- Reapply after ESO finishes setting up the next conversation line.
        zo_callLater(function()
            if dialogueCameraRevision == currentDialogue and settings.dialogueCamera
                and not IsPvP() and IsConversationActive() and DisableDialogueCloseup() then
                AllowDialogueFreeLook()
            end
        end, 50)
    end
end

local function EndDialogueCamera()
    dialogueLastDpadDirection = 0
    if dialogueCameraBefore == nil then
        return
    end
    local currentDialogue = dialogueCameraRevision
    -- Some dialogue options end one chatter interaction and start another.
    zo_callLater(function()
        if dialogueCameraRevision == currentDialogue then
            dialogueEndPending = true
            if not IsConversationActive() then
                RestoreDialogueCamera()
            end
        end
    end, 350)
end

local function CanPlay()
    return not IsUnitInCombat("player") and not IsUnitDead("player") and not IsMounted()
end

local function IsGameplayScene()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    if not scene then
        return false
    end
    local name = scene:GetName()
    return (name == "hud" or name == "hudui") and scene:GetState() == SCENE_SHOWN
end

local pose = { internal = false }
local function TryPlayEmote(index)
    pose.casualDue = nil
    pose.internal = true
    local ok, result = pcall(PlayEmoteByIndex, index)
    pose.internal = false
    return ok and result ~= false
end

local function GetDialogueNpcName()
    -- The interact tag follows the conversation partner even when free look moves the reticle.
    local npcUnitType = 2
    if type(GetUnitType) ~= "function" or type(GetUnitName) ~= "function"
        or GetUnitType("interact") ~= npcUnitType then
        return
    end
    local name = GetUnitName("interact")
    if not name or name == "" then
        return
    end
    local lowerName = name:lower()
    if lowerName:find("marked for death", 1, true) or lowerName:match("%f[%a]board%f[%A]") then
        return
    end
    return name
end

local function ResetDialogueGestureSession()
    dialogueGestureRevision = dialogueGestureRevision + 1
    dialogueGestureNpc = nil
    dialogueLastBody, dialogueLastChoiceAt = nil, nil
    dialogueGestureDue, dialogueInactiveSince = nil, nil
    dialogueGreetingSent = false
    EVENT_MANAGER:UnregisterForUpdate(dialogueGestureUpdate)
end

local function DelayOccasionalDialogueGesture()
    dialogueGestureDue = GetFrameTimeMilliseconds() + math.random(11000, 19000)
end

local function QueueDialogueGesture(greeting, requireConversation)
    local npc = dialogueGestureNpc
    if not settings.dialogueGestures or not npc or IsPvP() then
        return
    end
    local index = greeting and dialogueGreetingIndex or dialogueGestures[dialogueGesturePosition]
    if not index then
        return
    end

    DelayOccasionalDialogueGesture()
    dialogueGestureRevision = dialogueGestureRevision + 1
    local selected = dialogueGestureRevision
    zo_callLater(function()
        if selected ~= dialogueGestureRevision or not settings.dialogueGestures or not CanPlay()
            or IsPvP() or IsPlayerMoving() or IsLooting() or mode or pendingMode then
            return
        end
        local interaction = GetInteractionType()
        if (interaction == INTERACTION_CONVERSATION and GetDialogueNpcName() == npc)
            or (not greeting and not requireConversation and interaction == INTERACTION_NONE
                and IsGameplayScene()) then
            if TryPlayEmote(index) then
                resourceEmoteDue = math.max(resourceEmoteDue, GetFrameTimeMilliseconds() + 6000)
                if not greeting then
                    dialogueGesturePosition = dialogueGesturePosition % #dialogueGestures + 1
                end
            end
        end
    end, 180)
end

local function OnDialogueOptionSelected(optionIndex)
    if IsPvP() or not IsConversationActive() or type(optionIndex) ~= "number" or optionIndex < 1 then
        return false
    end
    if type(GetChatterOptionCount) == "function" and optionIndex > GetChatterOptionCount() then
        return false
    end

    if settings.dialogueCamera and dialogueCameraAvailable then
        KeepDialogueCamera()
    end
    if dialogueGestureNpc and GetDialogueNpcName() == dialogueGestureNpc then
        dialogueLastChoiceAt = GetFrameTimeMilliseconds()
        QueueDialogueGesture(false)
    end
    return false -- Let ESO handle the selected answer normally.
end

local function UpdateOccasionalDialogueGesture()
    if IsPvP() then
        ResetDialogueGestureSession()
        return
    end
    if not settings.dialogueGestures then
        EVENT_MANAGER:UnregisterForUpdate(dialogueGestureUpdate)
        return
    end

    local now = GetFrameTimeMilliseconds()
    if not IsConversationActive() then
        dialogueInactiveSince = dialogueInactiveSince or now
        if now - dialogueInactiveSince >= 1000 then
            ResetDialogueGestureSession()
        end
        return
    end
    dialogueInactiveSince = nil
    if GetDialogueNpcName() ~= dialogueGestureNpc then
        ResetDialogueGestureSession()
        return
    end
    if dialogueGestureDue and now >= dialogueGestureDue then
        QueueDialogueGesture(false, true)
    end
end

local function StartOccasionalDialogueGestures()
    if settings.dialogueGestures and #dialogueGestures > 0 and not IsPvP() then
        DelayOccasionalDialogueGesture()
        EVENT_MANAGER:UnregisterForUpdate(dialogueGestureUpdate)
        EVENT_MANAGER:RegisterForUpdate(dialogueGestureUpdate, 250, UpdateOccasionalDialogueGesture)
    end
end

local function BeginDialogueGestureSession(npc)
    if dialogueGestureNpc == npc then
        return
    end
    ResetDialogueGestureSession()
    dialogueGestureNpc = npc
    StartOccasionalDialogueGestures()
end

local function OnDialogueLineChanged(_, body)
    if IsPvP() then
        return
    end
    local npc = GetDialogueNpcName()
    if not npc then
        if dialogueGestureNpc and IsConversationActive() then
            ResetDialogueGestureSession()
        end
        return
    end
    BeginDialogueGestureSession(npc)
    if not dialogueGreetingSent then
        dialogueGreetingSent = true
        if not dialogueLastChoiceAt then
            QueueDialogueGesture(true)
        end
    elseif body and body ~= "" and dialogueLastBody and body ~= dialogueLastBody
        and (not dialogueLastChoiceAt or GetFrameTimeMilliseconds() - dialogueLastChoiceAt > 900) then
        -- Some controller dialogue paths do not call the hookable choice function.
        QueueDialogueGesture(false)
    end
    if body and body ~= "" then
        dialogueLastBody = body
    end
end

local function EndDialogueGestureSession()
    local endingSession = dialogueGestureRevision
    zo_callLater(function()
        if endingSession == dialogueGestureRevision and not IsConversationActive() then
            ResetDialogueGestureSession()
        end
    end, 350)
end

local function Normalize(value)
    return (value or ""):lower():gsub("[^%w]", "")
end

local function OnContractAccepted(_, journalIndex, questName)
    if IsPvP() then
        return
    end
    local index = emotes.dealBreaker
    if not index or type(questName) ~= "string" or not questName:lower():match("^contract:%s*%S") then
        return
    end

    local _, background = GetJournalQuestInfo(journalIndex)
    if questName:lower() ~= "contract: kvatch"
        and not (background and background:lower():find("dark brotherhood", 1, true)) then
        return
    end
    if type(GetEmoteCollectibleId) == "function" and type(IsCollectibleUnlocked) == "function" then
        local collectibleId = GetEmoteCollectibleId(index)
        if collectibleId and collectibleId > 0 and not IsCollectibleUnlocked(collectibleId) then
            return
        end
    end

    contractGestureRevision = contractGestureRevision + 1
    local request = contractGestureRevision
    local deadline = GetFrameTimeMilliseconds() + 8000
    local function PlayAfterAcceptance()
        local now = GetFrameTimeMilliseconds()
        if request ~= contractGestureRevision or now > deadline or IsPvP() or not CanPlay() then
            return
        end
        if not IsGameplayScene() or IsConversationActive() or IsLooting() or mode or pendingMode
            or (type(IsPlayerMoving) == "function" and IsPlayerMoving()) then
            zo_callLater(PlayAfterAcceptance, 200)
        elseif GetJournalQuestInfo(journalIndex) == questName and TryPlayEmote(index) then
            readinessDue = now + readinessIntervalMs
            resourceEmoteDue = math.max(resourceEmoteDue, now + 6000)
        end
    end
    zo_callLater(PlayAfterAcceptance, 200)
end

local function GetFirePrompt()
    if type(GetGameCameraInteractableActionInfo) ~= "function" then
        return
    end
    local action, name, blocked = GetGameCameraInteractableActionInfo()
    if blocked or not action or action == "" or not name or name == "" then
        return
    end
    if action == cachedFireAction and name == cachedFireName then
        return cachedFireMatch
    end
    cachedFireAction, cachedFireName, cachedFireMatch = action, name, nil
    local target = Normalize(zo_strformat(SI_UNIT_NAME, name))
    local prompt = Normalize(action)
    if target == "fire" or target == "campfire" or target == "firepit"
        or target:find("cookingfire", 1, true) or target:find("provisioningstation", 1, true)
        or prompt == "cookingfire" or prompt == "provisioningstation" then
        cachedFireMatch = target
    end
    return cachedFireMatch
end

local function MapIsShowing()
    if type(ZO_WorldMap_IsWorldMapShowing) == "function" then
        return ZO_WorldMap_IsWorldMapShowing()
    end
    if SCENE_MANAGER and type(SCENE_MANAGER.IsShowing) == "function" then
        return SCENE_MANAGER:IsShowing("gamepad_worldMap") or SCENE_MANAGER:IsShowing("worldMap")
    end
    return true
end

local function SaveFirePin(keepCurrentMap)
    if not firePinId or not settings.firePins or IsPvP() then
        return false
    end

    if not DoesCurrentMapMatchMapForPlayerLocation() then
        if keepCurrentMap or MapIsShowing() or type(SetMapToPlayerLocation) ~= "function" then
            firePinResult = "the current map did not match your location"
            return false
        end
        local result = SetMapToPlayerLocation()
        if result == SET_MAP_RESULT_MAP_CHANGED and CALLBACK_MANAGER then
            CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        end
        if not DoesCurrentMapMatchMapForPlayerLocation() then
            firePinResult = "ESO could not switch to the map for your location"
            return false
        end
    end

    local mapId = GetCurrentMapId()
    local x, y = GetMapPlayerPosition("player")
    if not mapId or mapId <= 0 or not x or not y or x <= 0 or x >= 1 or y <= 0 or y >= 1 then
        firePinResult = "ESO did not provide usable coordinates here"
        return false
    end

    local mapName = type(GetMapName) == "function" and GetMapName()
    firePinResult = string.format("recorded on %s (map %d)", mapName or "your local map", mapId)
    local key = tostring(mapId)
    local pins = settings.fireLocations[key] or {}
    local mergeDistanceSquared = firePinMergeDistance * firePinMergeDistance
    for _, pin in ipairs(pins) do
        local dx, dy = pin.x - x, pin.y - y
        if dx * dx + dy * dy <= mergeDistanceSquared then
            return true
        end
    end
    pins[#pins + 1] = {x = x, y = y}
    settings.fireLocations[key] = pins
    if MapIsShowing() then
        ZO_WorldMap_RefreshCustomPinsOfType(firePinId)
    end
    return true
end

local function RegisterFirePins()
    if type(ZO_WorldMap_AddCustomPin) ~= "function"
        or type(ZO_WorldMap_SetCustomPinEnabled) ~= "function"
        or type(ZO_WorldMap_RefreshCustomPinsOfType) ~= "function"
        or type(GetCurrentMapId) ~= "function"
        or type(GetMapPlayerPosition) ~= "function"
        or type(DoesCurrentMapMatchMapForPlayerLocation) ~= "function" then
        return
    end

    ZO_WorldMap_AddCustomPin(firePinType, function(pinManager)
        if IsPvP() then
            return
        end
        local pins = settings.fireLocations[tostring(GetCurrentMapId())]
        if firePinId and settings.firePins and pins then
            for _, pin in ipairs(pins) do
                pinManager:CreatePin(firePinId, pin, pin.x, pin.y)
            end
        end
    end, nil, {
        level = 40,
        size = 24,
        texture = "/esoui/art/icons/housing_uni_exc_housingu33provisioningsnakecampfire001.dds",
    })
    firePinId = _G[firePinType]
    if firePinId then
        ZO_WorldMap_SetCustomPinEnabled(firePinId, settings.firePins)
        if SCENE_MANAGER and type(SCENE_MANAGER.GetScene) == "function" and SCENE_SHOWN then
            for _, sceneName in ipairs({"gamepad_worldMap", "worldMap"}) do
                local scene = SCENE_MANAGER:GetScene(sceneName)
                if scene then
                    scene:RegisterCallback("StateChange", function(_, state)
                        if state == SCENE_SHOWN and settings.firePins then
                            ZO_WorldMap_RefreshCustomPinsOfType(firePinId)
                        end
                    end)
                end
            end
        end
    end
end

local function ResetFireIdle()
    fireTarget, fireLookSince, firePhase, firePhaseEndsAt = nil, nil, nil, nil
end

-- No duration field is exposed. Match the command and the display name.
function pose.isHeld(key)
    if key == "situps" or key == "situp" then return false end
    return key == "sit" or key:match("^sit%d+$") or key:find("^sitground")
        or key:find("^sitchair") or key:find("^sitting") or key:find("^siton")
        or key:find("^sitcross") or key:find("^chair") or key:find("^lean")
        or key:find("^walllean") or key:find("^kneel") or key:find("^sleep")
        or key:find("^liedown") or key:find("^laydown") or key:find("^lounge")
        or key:find("^dance") or key:find("^meditate") or key:find("^crouch")
        or key == "armscrossed" or key == "crossarms" or key == "handsonhips"
        or key == "flute" or key == "lute" or key == "drum"
        or key == "talesoftributeidle" or key == "idletribute"
end

function pose.set(label)
    pose.ticket = (pose.ticket or 0) + 1
    pose.label = label
    readinessDue, sneakStillSince, crouchStartedAt = nil, nil, nil
    needsFirstReadinessEmote = false
    swimExitTime = nil
    ResetFireIdle()
    -- Do not let the end of a timed loot animation cancel a new manual pose.
    if label and (mode or pendingMode) then
        revision = revision + 1
        mode, activeIndex, pendingMode = nil, nil, nil
    end
end

function pose.observe(index)
    if pose.internal or type(index) ~= "number" then return end
    local command, _, _, name = GetEmoteInfo(index)
    local key = Normalize(command)
    if pose.isHeld(key) or pose.isHeld(Normalize(name)) then
        pose.set(command or name or "manual")
    elseif pose.label and (key == "idle" or pose.label ~= "manual") then
        pose.set(nil)
    end
end

-- Use an explicit command when the client starts a pose outside the Lua emote path.
function pose.lean()
    local index = pose.leanIndex
    if not index then
        d("Wall Lean Back missing. Use /readiness hold and select your pose.")
        return
    end
    if not CanPlay() or IsPlayerMoving() then
        d("Stand still on foot outside combat before using /walllean.")
        return
    end
    pose.set("manual")
    local ticket = pose.ticket
    local function play(left)
        if ticket ~= pose.ticket then return end
        if not CanPlay() or IsPlayerMoving() or IsLooting() or IsConversationActive() then
            pose.set(nil)
            return
        end
        if not IsGameplayScene() and left > 0 then
            zo_callLater(function() play(left - 1) end, 200)
            return
        end
        if not IsGameplayScene() or not TryPlayEmote(index) then
            pose.set(nil)
            d("Wall lean unavailable. Close chat or use /readiness hold before the wheel.")
        end
    end
    zo_callLater(function() play(20) end, 250)
end

function pose.slot(slot, bar)
    if pose.internal or not bar or type(slot) ~= "number" then return end
    if bar ~= HOTBAR_CATEGORY_EMOTE_WHEEL and bar ~= HOTBAR_CATEGORY_QUICKSLOT_WHEEL then return end
    if not ACTION_TYPE_EMOTE or GetSlotType(slot, bar) ~= ACTION_TYPE_EMOTE then return end
    local index = GetEmoteIndex(GetSlotBoundId(slot, bar))
    if index then pose.observe(index) end
end

function pose.install()
    local function observe(index)
        if not pose.internal then pcall(pose.observe, index) end
    end
    if type(SecurePostHook) == "function" then
        local ok, result = pcall(SecurePostHook, "PlayEmoteByIndex", observe)
        pose.hooked = ok and result ~= false
    end
    if not pose.hooked and type(ZO_PreHook) == "function" then
        local ok, result = pcall(ZO_PreHook, "PlayEmoteByIndex", observe)
        pose.hooked = ok and result ~= false
    end
    if SecurePostHook and GetSlotType and GetSlotBoundId and GetEmoteIndex then
        local function used(slot, bar)
            pcall(pose.slot, slot, bar)
        end
        if type(UseSlot) == "function" then pcall(SecurePostHook, "UseSlot", used) end
        if type(UseHotbarSlot) == "function" then pcall(SecurePostHook, "UseHotbarSlot", used) end
    end
    if SLASH_COMMANDS then
        SLASH_COMMANDS["/walllean"] = pose.lean
        if ZO_PreHook then
            for slash, callback in pairs(SLASH_COMMANDS) do
                if type(slash) == "string" and type(callback) == "function" and (slash == "/leanback" or slash == "/leanbackcoin" or slash == "/sit" or slash:match("^/sitground%d*$")) then
                    local label = slash
                    pcall(ZO_PreHook, SLASH_COMMANDS, label, function()
                        if not pose.internal then pose.set(label) end
                    end)
                end
            end
        end
    end
end

local function StartFirePhase(now, warming)
    local index = warming and fireWarmHandsIndex or fireSitEmotes[math.random(#fireSitEmotes)]
    if TryPlayEmote(index) then
        firePhase = warming and "warming" or "sitting"
        if fireWarmHandsIndex then
            firePhaseEndsAt = now + (warming and fireWarmDurationMs or fireSitDurationMs)
        else
            firePhaseEndsAt = nil
        end
        return true
    end

    if warming then
        -- A locked emote or a client that rejects playback can still use the sitting idle.
        fireWarmHandsIndex = nil
        return StartFirePhase(now, false)
    end
    settings.fireSit = false
    ResetFireIdle()
    d("Corpse Loot Emote: ESO blocked the fire sitting emote. Fire idle was turned off.")
    return false
end

local function UpdateFireIdle(now)
    if not settings.fireSit or #fireSitEmotes == 0 then
        return false
    end
    if firePhase then
        if firePhaseEndsAt and now >= firePhaseEndsAt then
            return StartFirePhase(now, firePhase == "sitting")
        end
        return true
    end

    local prompt = GetFirePrompt()
    if not prompt then
        fireTarget, fireLookSince = nil, nil
        return false
    end
    if prompt ~= fireTarget then
        fireTarget, fireLookSince = prompt, now
    elseif now - fireLookSince >= fireWaitMs then
        if not StartFirePhase(now, fireWarmHandsIndex ~= nil) then
            return false
        end
        SaveFirePin(true)
    end
    return true
end

local function ShuffleReadiness()
    local count = #readinessSequence
    for index = count, 2, -1 do
        local other = math.random(index)
        readinessSequence[index], readinessSequence[other] = readinessSequence[other], readinessSequence[index]
    end
    if count > 1 and readinessSequence[1] == lastReadinessEmote then
        local other = math.random(2, count)
        readinessSequence[1], readinessSequence[other] = readinessSequence[other], readinessSequence[1]
    end
    readinessPosition = 1
end

local function RememberCorpsePrompt(now)
    if not emotes.corpse or not DoesUnitExist("reticleover") then
        return
    end
    if not IsUnitDead("reticleover") then return end
    local target = zo_strformat(SI_UNIT_NAME, GetUnitName("reticleover"))
    if not target or target == "" then return end
    -- A named interaction can arrive after the reticle has moved on.
    deadName, deadAt = target, now
    local action, name = GetGameCameraInteractableActionInfo()
    if action and action ~= "" and name and target == zo_strformat(SI_UNIT_NAME, name) then
        lastCorpsePrompt, lastCorpsePromptAt = target, now
    end
end

local function IsResourceLow(powerType)
    local current, maximum, effectiveMaximum = GetUnitPower("player", powerType)
    local capacity = effectiveMaximum and effectiveMaximum > 0 and effectiveMaximum or maximum
    return capacity and capacity > 0 and current and current < capacity * 0.4
end

local function UpdateResourceEmotes(now)
    if now < resourceCheckAt or not (emotes.breathless or emotes.headache) then
        return false
    end
    resourceCheckAt = now + 1000
    local lowStamina = emotes.breathless and IsResourceLow(COMBAT_MECHANIC_FLAGS_STAMINA)
    if not lowStamina then
        breathlessPlayed = false
    end
    if now < resourceEmoteDue then
        return false
    end

    local index
    if lowStamina and not breathlessPlayed then
        index = emotes.breathless
        resourceEmoteDue = now + 6000
    elseif emotes.headache and IsResourceLow(COMBAT_MECHANIC_FLAGS_MAGICKA) then
        index = emotes.headache
        resourceEmoteDue = now + 12000
    end
    if index and TryPlayEmote(index) then
        if index == emotes.breathless then
            breathlessPlayed = true
        end
        readinessDue = now + readinessIntervalMs
        return true
    end
    return false
end

local function SetupTownPersonality()
    settings.townRoles = settings.townRoles or {}
    local key = tostring(GetCurrentCharacterId())
    local cfg = settings.townRoles[key] or { places = {} }
    settings.townRoles[key] = cfg
    local cities = {}
    for name in string.gmatch([[Daggerfall|Wayrest|Shornhelm|Sentinel|Evermore|Camlorn|Aldcroft|Koeglin Village|Port Hunding|Stonetooth Fortress|Bergama|Hallin's Stand|Northpoint|Davon's Watch|Ebonheart|Kragenmoor|Mournhold|Narsis|Stormhold|Windhelm|Fort Amol|Riften|Shor's Stone|Nimalten|Dhalmora|Bleakrock Village|Vulkhel Guard|Skywatch|Firsthold|Mistral|Elden Root|Haven|Southpoint|Marbruk|Woodhearth|Velyn Harbor|Baandari Trading Post|Rawl'kha|Arenthia|Dune|Belkarth|Dragonstar|The Hollow City|Hollow City|Orsinium|Abah's Landing|Anvil|Kvatch|Vivec City|Balmora|Seyda Neen|Sadrith Mora|Suran|Ald'ruhn|Brass Fortress|The Brass Fortress|Alinor|Shimmerene|Lillandril|Dusk|Lilmoth|Rimmen|Riverhold|Hakoshae|Senchal|Solitude|Morthal|Dragon Bridge|Markarth|Leyawiin|Gideon|Fargrave|Gonfalon Bay|Vastyr|Necrom|Skingrad|Sutch|Sunport|Hegathe]], "[^|]+") do
        cities[string.lower(name)] = true
    end
    local wild, town, candidate, attempts, nextTry, note
    local timer = "CorpseLootEmoteTownRoles"
    local actor = GAMEPLAY_ACTOR_CATEGORY_PLAYER
    local function clean(name)
        return string.lower((name or ""):gsub("%^.*", ""):gsub("’", "'"))
    end
    local function location()
        local place = clean(GetPlayerLocationName())
        local zone = clean(GetUnitZone("player"))
        if place == "" then place = zone end
        local id = zone .. "/" .. place
        local role = cfg.places[id] or (cities[place] and "town" or "wild")
        return id, role, place
    end
    local function discover()
        local kind = COLLECTIBLE_CATEGORY_TYPE_PERSONALITY
        if not kind or not actor or not UseCollectible or
            (IsProtectedFunction and IsProtectedFunction("UseCollectible")) then
            return "Personality switching unavailable."
        end
        for i = 1, GetTotalCollectiblesByCategoryType(kind) do
            local id = GetCollectibleIdFromType(kind, i)
            if id and id > 0 and IsCollectibleUnlocked(id) then
                local name = clean(GetCollectibleInfo(id))
                if name == "thief" or name == "the thief" then wild = id end
                if name == "deadlands firewalker" then town = id end
            end
        end
        if not wild then return "Thief not found or locked." end
        if not town then return "Deadlands Firewalker not found or locked." end
    end
    local function tick()
        if IsPvP() or not IsGameplayScene() or IsConversationActive() or IsLooting()
            or mode or pendingMode or IsUnitInCombat("player") or IsUnitDead("player")
            or IsMounted() or IsUnitSwimming("player") or GetUnitStealthState("player") ~= STEALTH_STATE_NONE then
            candidate = nil
            note = "Paused"
            return
        end
        local _, role, place = location()
        if place == "" then candidate = nil return end
        local target = role == "town" and town or wild
        if candidate ~= target then
            candidate, attempts, nextTry, note = target, 0, 0, "Checking area"
            return
        end
        if IsCollectibleActive(target, actor) then
            attempts, note = 0, "Equipped"
            return
        end
        local now = GetFrameTimeMilliseconds()
        if now < nextTry then return end
        if attempts >= 3 then note = "Switch failed. Try /townidle on." return end
        attempts, nextTry, note = attempts + 1, now + 6000, "Switch requested"
        UseCollectible(target, actor)
    end
    local function stop()
        EVENT_MANAGER:UnregisterForUpdate(timer)
        candidate = nil
    end
    local function start()
        stop()
        local ok, err = pcall(discover)
        if not ok or err then
            cfg.enabled = false
            d("Town idle: " .. tostring(err))
            return
        end
        cfg.enabled, note = true, "Waiting"
        EVENT_MANAGER:RegisterForUpdate(timer, 2000, function()
            local success, reason = pcall(tick)
            if not success then
                stop()
                cfg.enabled = false
                d("Town idle stopped: " .. tostring(reason))
            end
        end)
    end
    SLASH_COMMANDS["/townidle"] = function(arg)
        arg = clean(arg)
        if arg == "on" then start()
        elseif arg == "off" then stop() cfg.enabled = false
        elseif arg == "town" or arg == "wild" or arg == "reset" then
            local id, _, place = location()
            if place == "" then return end
            if arg == "reset" then cfg.places[id] = nil else cfg.places[id] = arg end
            candidate = nil
        end
        local id, role = location()
        d("Town idle: " .. (cfg.enabled and note or "Off") .. " | " .. id .. " -> " ..
            (role == "town" and "Deadlands Firewalker" or "Thief") .. ". /townidle on/off/town/wild/reset")
    end
    if cfg.enabled then start() end
end

local bow = {}
function bow.reset()
    bow.since, bow.fired, bow.pair = nil, nil, nil
    CorpseLootEmoteBowHoldUntil = nil
end

function bow.activePair()
    if not settings.sneakIdle or not settings.bowKneel or not emotes.chest
        or type(ArePlayerWeaponsSheathed) ~= "function" or ArePlayerWeaponsSheathed()
        or type(GetActiveWeaponPairInfo) ~= "function" or type(GetItemWeaponType) ~= "function"
        or not BAG_WORN or not WEAPONTYPE_BOW then return end
    local pair = GetActiveWeaponPairInfo()
    local slot
    if pair and pair == ACTIVE_WEAPON_PAIR_MAIN then slot = EQUIP_SLOT_MAIN_HAND
    elseif pair and pair == ACTIVE_WEAPON_PAIR_BACKUP then slot = EQUIP_SLOT_BACKUP_MAIN end
    if slot and GetItemWeaponType(BAG_WORN, slot) == WEAPONTYPE_BOW then return pair end
end

function bow.tick(now)
    -- Latch after playback even if ESO sheathes on emote start.
    if bow.fired then
        CorpseLootEmoteBowHoldUntil = now + 600
        return true
    end
    local pair = bow.activePair()
    if not pair then bow.reset() return false end
    sneakStillSince, crouchStartedAt = nil, nil
    CorpseLootEmoteBowHoldUntil = now + 600
    if bow.pair ~= pair then bow.pair, bow.since = pair, now end
    if type(IsBlockActive) == "function" and IsBlockActive() then bow.since = now end
    if now - bow.since >= 5000 then
        bow.fired = true
        if TryPlayEmote(emotes.chest) then
            if settings.bowCue and SOUNDS and SOUNDS.DEFAULT_CLICK and type(PlaySound) == "function" then
                pcall(PlaySound, SOUNDS.DEFAULT_CLICK)
            end
        else
            bow.reset()
            settings.bowKneel = false
            d("Bow kneel disabled. ESO rejected /kneel.")
        end
    end
    return true
end

local function UpdateCharacterIdle()
    if pose.label and (IsPlayerMoving() or not CanPlay()) then pose.set(nil) end
    local swimming = type(IsUnitSwimming) == "function" and IsUnitSwimming("player")
    if not IsGameplayScene() then
        -- Discard pending emotes while the UI owns the preview.
        bow.reset()
        readinessDue, sneakStillSince, crouchStartedAt = nil, nil, nil
        wasSwimming, swimExitTime = swimming, nil
        needsFirstReadinessEmote = false
        ResetFireIdle()
        return
    end

    local now = GetFrameTimeMilliseconds()
    local inPvP = IsPvP()
    if not inPvP then
        RememberCorpsePrompt(now)
    end
    if pose.label then
        bow.reset()
        wasSwimming = swimming
        return
    end
    if inPvP or swimming then
        swimExitTime = nil
    elseif wasSwimming and dustOffIndex then
        swimExitTime = now
    end
    wasSwimming = not inPvP and swimming
    if swimExitTime and now - swimExitTime > 5000 then
        swimExitTime = nil
    end

    local stealth = GetUnitStealthState("player")
    local sneaking = stealth ~= nil and stealth ~= STEALTH_STATE_NONE
    local conversation = IsConversationActive()
    local interacting = conversation or (type(GetInteractionType) == "function" and INTERACTION_NONE ~= nil
        and GetInteractionType() ~= INTERACTION_NONE)
    local canPlay = CanPlay()
    if swimming or not canPlay or IsPlayerMoving() or mode or pendingMode or IsLooting() or interacting then
        if not canPlay then
            breathlessPlayed = false
        end
        bow.reset()
        readinessDue, sneakStillSince, crouchStartedAt = nil, nil, nil
        ResetFireIdle()
        return
    end

    if sneaking then
        readinessDue = nil
        ResetFireIdle()
        if bow.tick(now) then return end
        if settings.sneakIdle and crouchIndex then
            sneakStillSince = sneakStillSince or now
            if not crouchStartedAt and now - sneakStillSince >= 500 then
                if TryPlayEmote(crouchIndex) then
                    crouchStartedAt = now
                else
                    settings.sneakIdle = false
                    d("Corpse Loot Emote: ESO blocked /crouch.")
                end
            end
        end
        return
    end

    bow.reset()
    if crouchStartedAt and stealth == STEALTH_STATE_NONE and now - crouchStartedAt <= 600 then
        settings.sneakIdle = false
        d("Corpse Loot Emote: sneak ended just after /crouch. Sneak idle was turned off.")
    end
    sneakStillSince, crouchStartedAt = nil, nil
    if swimExitTime and stealth == STEALTH_STATE_NONE then
        if now - swimExitTime >= 450 then
            swimExitTime = nil
            if TryPlayEmote(dustOffIndex) then
                readinessDue = now + readinessIntervalMs
            end
        end
        return
    end
    if not inPvP and stealth == STEALTH_STATE_NONE and UpdateFireIdle(now) then
        readinessDue = nil
        return
    end
    if not inPvP and stealth == STEALTH_STATE_NONE and UpdateResourceEmotes(now) then
        return
    end
    local nextReadinessEmote = snowReadiness and shiveringColdIndex or readinessSequence[readinessPosition]
    if settings.readiness and nextReadinessEmote and (snowReadiness or nextReadinessEmote ~= lastReadinessEmote)
        and stealth == STEALTH_STATE_NONE then
        local casual = settings.casualReturn and not snowReadiness and pose.casual
        if not readinessDue then
            readinessDue = now + (needsFirstReadinessEmote and 1000 or readinessIntervalMs)
            pose.casualDue = nil
        end
        if casual and pose.casualDue and now >= pose.casualDue and now < readinessDue then
            if not TryPlayEmote(casual) then
                settings.casualReturn = false
                d("Idle Casual rejected. Continuing normal readiness.")
            end
        end
        if now >= readinessDue then
            if TryPlayEmote(nextReadinessEmote) then
                needsFirstReadinessEmote = false
                if not snowReadiness then
                    lastReadinessEmote = nextReadinessEmote
                    if readinessPosition == #readinessSequence then
                        ShuffleReadiness()
                    else
                        readinessPosition = readinessPosition + 1
                    end
                end
                local held = readinessPoses[nextReadinessEmote]
                if casual then
                    pose.casualDue = now + (held and readinessPoseHoldMs or 5000)
                    readinessDue = now + readinessIntervalMs
                else
                    readinessDue = now + (held and readinessPoseHoldMs or readinessIntervalMs)
                end
            elseif snowReadiness then
                snowReadiness = false
                readinessDue = now + readinessIntervalMs
                d("Corpse Loot Emote: ESO blocked Shivering Cold. Normal readiness restored.")
            else
                settings.readiness = false
                d("Corpse Loot Emote: ESO blocked readiness emote playback.")
            end
        end
    end
    if not settings.readiness and not settings.sneakIdle and not (settings.fireSit and #fireSitEmotes > 0)
        and not (dustOffIndex and type(IsUnitSwimming) == "function") and not emotes.corpse
        and not emotes.breathless and not emotes.headache then
        EVENT_MANAGER:UnregisterForUpdate(idleUpdateName)
    end
end

local function RefreshCharacterIdle()
    bow.reset()
    EVENT_MANAGER:UnregisterForUpdate(idleUpdateName)
    readinessDue, sneakStillSince, crouchStartedAt = nil, nil, nil
    fireTarget, fireLookSince = nil, nil
    if type(IsPlayerMoving) ~= "function" or type(GetUnitStealthState) ~= "function"
        or STEALTH_STATE_NONE == nil then
        return false
    end
    if (settings.sneakIdle and crouchIndex)
        or (settings.readiness and (snowReadiness or #readinessSequence > 0))
        or (settings.fireSit and #fireSitEmotes > 0 and type(GetGameCameraInteractableActionInfo) == "function")
        or (dustOffIndex and type(IsUnitSwimming) == "function") or emotes.corpse
        or emotes.breathless or emotes.headache then
        EVENT_MANAGER:RegisterForUpdate(idleUpdateName, 150, UpdateCharacterIdle)
        return true
    end
    return false
end

local function StopEmote()
    revision = revision + 1
    pendingMode = nil
    if mode and not IsPvP() and CanPlay() and (mode == "menu" or IsGameplayScene()) then
        TryPlayEmote(idleIndex)
    end
    mode = nil
    activeIndex = nil
end

local function PlayInteractionEmote(nextMode, index, durationMs)
    if not index or not idleIndex or IsPvP() or not CanPlay()
        or (nextMode ~= "menu" and not IsGameplayScene()) then
        return
    end
    if activeIndex ~= index and not TryPlayEmote(index) then
        if index == emotes.corpse then lootEmoteStatus = "corpse emote rejected" end
        d("Corpse Loot Emote: ESO blocked emote playback.")
        return
    end
    if index == emotes.corpse then lootEmoteStatus = "corpse emote requested (" .. nextMode .. ")" end
    mode = nextMode
    activeIndex = index
    revision = revision + 1
    if mode == "timed" then
        local activeRevision = revision
        zo_callLater(function()
            if revision == activeRevision then
                StopEmote()
            end
        end, durationMs)
    end
    return true
end

local function StartEmote(nextMode, index, durationMs)
    if not index or not idleIndex or pendingMode or IsPvP() or IsUnitDead("player") or IsMounted() then
        return
    end
    if type(ArePlayerWeaponsSheathed) ~= "function" then
        return
    end
    if CanPlay() and ArePlayerWeaponsSheathed()
        and (nextMode == "menu" or (not IsLooting() and IsGameplayScene())) then
        PlayInteractionEmote(nextMode, index, durationMs)
        return
    end

    mode = nil
    activeIndex = nil
    pendingMode = nextMode
    if index == emotes.corpse then lootEmoteStatus = "waiting for combat, sheathing or gameplay" end
    revision = revision + 1
    local sheathRevision = revision
    local checks = 0
    local retryAt = 0
    local stowedOnPreviousCheck = false

    local function WaitForSheathe()
        if revision ~= sheathRevision then
            return
        end
        if IsPvP() or IsUnitDead("player") or IsMounted() or (nextMode == "menu" and not IsLooting()) then
            pendingMode = nil
            return
        end

        checks = checks + 1
        if CanPlay() and (nextMode == "menu" or (not IsLooting() and IsGameplayScene())) then
            if ArePlayerWeaponsSheathed() then
                if stowedOnPreviousCheck then
                    pendingMode = nil
                    PlayInteractionEmote(nextMode, index, durationMs)
                    return
                end
                stowedOnPreviousCheck = true
            else
                stowedOnPreviousCheck = false
                local now = GetFrameTimeMilliseconds()
                if now >= retryAt and type(TogglePlayerWield) == "function"
                    and not (type(IsProtectedFunction) == "function" and IsProtectedFunction("TogglePlayerWield")) then
                    retryAt = now + sheathRetryIntervalMs
                    pcall(TogglePlayerWield)
                end
            end
        end

        if checks < sheathCheckLimit then
            zo_callLater(WaitForSheathe, sheathCheckIntervalMs)
        else
            pendingMode = nil
            if index == emotes.corpse then
                lootEmoteStatus = not CanPlay() and "still in combat or busy" or not ArePlayerWeaponsSheathed()
                    and "weapons still drawn" or "loot menu or another screen still open"
            end
            if not reportedSheatheFailure and CanPlay() and not ArePlayerWeaponsSheathed() then
                reportedSheatheFailure = true
                d("Corpse Loot Emote: weapons stayed drawn, so the emote was skipped.")
            end
        end
    end

    zo_callLater(WaitForSheathe, sheathCheckIntervalMs)
end

local function FindEmotes()
    local byCommand, byName = {}, {}
    local tribute
    for index = 1, GetNumEmotes() do
        local command, _, _, displayName = GetEmoteInfo(index)
        local slash = Normalize(command)
        local name = Normalize(displayName)
        byCommand[slash] = index
        byName[name] = index
        if slash == "talesoftributeidle" or slash == "idletalesoftribute"
            or slash == "tributeidle" or slash == "idletribute"
            or name == "talesoftributeidle" or name == "idletalesoftribute" then
            tribute = index
        end
    end

    dialogueGestures = {}
    dialogueGesturePosition = 1
    for _, command in ipairs({"shrug", "yes"}) do
        local index = byCommand[command] or byName[command]
        if index then
            dialogueGestures[#dialogueGestures + 1] = index
        end
    end
    dialogueGreetingIndex = byCommand.wave or byName.wave or byCommand.hello or dialogueGestures[1]
    pose.leanIndex = byCommand.leanback or byName.wallleanback or byCommand.wallleanback or byName.leanback
    idleIndex = byCommand.idle
    pose.casual = byName.idlecasual or byCommand.idlecasual or byName.casualidle or byCommand.casualidle
    if pose.casual == idleIndex then pose.casual = nil end
    crouchIndex = byCommand.crouch or byName.crouch
    dustOffIndex = byCommand.dustoff or byName.dustoff
    shiveringColdIndex = byName.shiveringcold or byCommand.colder
    if not shiveringColdIndex then
        snowReadiness = false
    end
    fireWarmHandsIndex = byCommand.warmhands or byName.warmhands
    if fireWarmHandsIndex and type(GetEmoteCollectibleId) == "function"
        and type(IsCollectibleUnlocked) == "function" then
        local collectible = GetEmoteCollectibleId(fireWarmHandsIndex)
        if collectible and collectible > 0 and not IsCollectibleUnlocked(collectible) then
            fireWarmHandsIndex = nil
        end
    end
    fireSitEmotes = {}
    local addedSits = {}
    for pose = 1, 6 do
        local key = "sitground" .. pose
        local alias = pose == 1 and "sit" or "sit" .. pose
        local index = byCommand[key] or byName[key] or byCommand[alias]
        if pose == 1 then
            index = index or byCommand.sitground or byCommand.sit1 or byName.sitground
        end
        if index and not addedSits[index] then
            addedSits[index] = true
            fireSitEmotes[#fireSitEmotes + 1] = index
        end
    end
    readinessSequence = {}
    readinessPoses = {}
    local added = {}
    for _, command in ipairs(readinessCommands) do
        local index = byCommand[command] or byName[command]
        if command == "preen" then
            index = index or byName.preening
        end
        local isPose = command == "armscrossed" or command == "handsonhips"
        if index and not added[index] then
            readinessSequence[#readinessSequence + 1] = index
            added[index] = true
            if isPose then
                readinessPoses[index] = true
            end
        end
    end
    ShuffleReadiness()
    emotes.corpse = tribute
    emotes.chest = byCommand.kneel
    emotes.eat = byCommand.eat or byName.eat
    emotes.drink = byCommand.drink or byName.drink
    if type(GetUnitPower) == "function" then
        emotes.breathless = COMBAT_MECHANIC_FLAGS_STAMINA and (byCommand.breathless or byName.breathless)
        emotes.headache = COMBAT_MECHANIC_FLAGS_MAGICKA and (byCommand.headache or byName.headache)
    end
    emotes.dealBreaker = byName.dealbreaker or byCommand.dealbreaker
    for kind, command in pairs({corpse = settings.command, chest = settings.chest}) do
        local slash = Normalize(command)
        if slash ~= "" then
            emotes[kind] = byCommand[slash] or (kind == "corpse" and tribute or nil)
        end
    end
end

local function IsChestName(name)
    local words = " " .. (name or ""):lower():gsub("[^%a]+", " ") .. " "
    return words:find(" chest ", 1, true) or words:find(" lockbox ", 1, true)
        or words:find(" strongbox ", 1, true)
end

local function IsCorpseTarget()
    local name, targetType = GetLootTargetInfo()
    if INTERACT_TARGET_TYPE_AOE_LOOT and targetType == INTERACT_TARGET_TYPE_AOE_LOOT then
        return true
    end

    local action, promptName = GetGameCameraInteractableActionInfo()
    local lootName = name and name ~= "" and name or promptName
    if lootName and lootName ~= "" then
        lootName = zo_strformat(SI_UNIT_NAME, lootName)
    else
        lootName = nil
    end

    if DoesUnitExist("reticleover") then
        local target = zo_strformat(SI_UNIT_NAME, GetUnitName("reticleover"))
        if lootName and target == lootName then
            return IsUnitDead("reticleover")
        end
    end
    if INTERACT_TARGET_TYPE_CLIENT_CHARACTER and targetType == INTERACT_TARGET_TYPE_CLIENT_CHARACTER then
        return true
    end

    if lootName and lootName == deadName and deadAt and GetFrameTimeMilliseconds() - deadAt <= corpsePromptWindowMs then
        return true
    end
    -- Auto-loot can remove the dead unit tag before the receipt callback runs.
    if lastCorpsePromptAt and GetFrameTimeMilliseconds() - lastCorpsePromptAt <= corpsePromptWindowMs then
        if lootName then
            return lootName == lastCorpsePrompt
        end
        return (not action or action == "") and not DoesUnitExist("reticleover") and not IsLooting()
            and (targetType == nil or targetType == INTERACT_TARGET_TYPE_NONE)
    end
    return false
end

local function GetLootKind()
    if IsCorpseTarget() then
        return "corpse"
    end
    local name = GetLootTargetInfo()
    if not name or name == "" then
        local _, targetName = GetGameCameraInteractableActionInfo()
        name = targetName
    end
    if IsChestName(name) then
        return "chest"
    end
end

local function OnLoot()
    if IsPvP() then
        return
    end
    local kind = GetLootKind() or openedLootKind
    if not kind and recentLootKind and GetFrameTimeMilliseconds() - recentLootClosedAt <= 900 then
        local name = GetLootTargetInfo()
        if not name or name == "" then
            kind = recentLootKind
        end
    end
    if not kind then
        local name, targetType = GetLootTargetInfo()
        local action, promptName = GetGameCameraInteractableActionInfo()
        lootEmoteStatus = string.format("unrecognised source %s (target %s, prompt %s)",
            name and name ~= "" and zo_strformat(SI_UNIT_NAME, name) or promptName or "?",
            tostring(targetType), action or "?")
        return
    end
    recognisedLootReceipts = recognisedLootReceipts + 1
    if not emotes[kind] or not idleIndex then
        lootEmoteStatus = kind .. " detected, but its emote or /idle is missing"
        return
    end
    lootEmoteStatus = kind .. " loot received"
    if IsLooting() or mode == "menu" or pendingMode == "menu" then
        receivedLootKind = kind
        if IsLooting() and not openedLootKind and not mode and not pendingMode then
            openedLootKind = kind
            StartEmote("menu", emotes[kind])
        end
    end
    if not IsLooting() and mode ~= "menu" and pendingMode ~= "menu" then
        StartEmote("timed", emotes[kind], autoLootDurationMs)
    end
end

local function OnCorpseInteraction(_, result, name)
    if IsPvP() or result ~= CLIENT_INTERACT_RESULT_SUCCESS or not name or name == "" or not emotes.corpse then
        return
    end
    local now = GetFrameTimeMilliseconds()
    name = zo_strformat(SI_UNIT_NAME, name)
    local currentDead = DoesUnitExist("reticleover") and IsUnitDead("reticleover")
        and name == zo_strformat(SI_UNIT_NAME, GetUnitName("reticleover"))
    local cachedDead = lastCorpsePrompt == name and lastCorpsePromptAt
        and now - lastCorpsePromptAt <= corpsePromptWindowMs
    if not currentDead and not cachedDead and not (name == deadName and deadAt and now - deadAt <= corpsePromptWindowMs) then
        lootEmoteStatus = "interaction with " .. name .. " seen; no corpse match"
        return
    end

    corpseInteractionRevision = corpseInteractionRevision + 1
    local interaction = corpseInteractionRevision
    local receipts = recognisedLootReceipts
    lootEmoteStatus = "corpse interaction recognised for " .. name
    zo_callLater(function()
        if interaction ~= corpseInteractionRevision or receipts ~= recognisedLootReceipts
            or IsPvP() or (openedLootKind and openedLootKind ~= "corpse") then
            return
        end
        lootEmoteStatus = "corpse interaction used for " .. name .. " (no loot receipt)"
        if IsLooting() then
            openedLootKind = "corpse"
            if mode ~= "menu" then
                StartEmote("menu", emotes.corpse)
            end
        elseif mode ~= "menu" and pendingMode ~= "menu" then
            StartEmote("timed", emotes.corpse, autoLootDurationMs)
        end
    end, 275)
end

local function ReadBoughtFood(slot, session)
    local bag = BAG_BACKPACK
    local id = GetItemId(bag, slot)
    if not id or id <= 0 then
        return
    end
    local name = zo_strformat(SI_UNIT_NAME, GetItemName(bag, slot))
    local key = Normalize(name)
    local receipt = session.receiptIds[id] or (not session.linkedKeys[key] and session.receipts[key])
    if not receipt then
        return
    end

    local itemType = GetItemType(bag, slot)
    if itemType ~= ITEMTYPE_FOOD and itemType ~= ITEMTYPE_DRINK
        and type(GetItemLinkItemType) == "function" and type(GetItemLink) == "function" then
        itemType = GetItemLinkItemType(GetItemLink(bag, slot, LINK_STYLE_DEFAULT))
    end
    local kind = itemType == ITEMTYPE_FOOD and "eat" or itemType == ITEMTYPE_DRINK and "drink"
    if not kind or IsItemPlayerLocked(bag, slot) then
        session.skip = name .. " matched the purchase, but ESO reports it as locked or outside the food and drink types."
        return
    end
    local quality = GetItemDisplayQuality(bag, slot)
    local isRum = kind == "drink" and Normalize(name) == "alabasterhoneyrum"
    if quality ~= ITEM_DISPLAY_QUALITY_TRASH and quality ~= ITEM_DISPLAY_QUALITY_NORMAL
        and not (isRum and quality == ITEM_DISPLAY_QUALITY_MAGIC) then
        session.skip = name .. " was kept because its quality is outside the tavern rules."
        return
    end
    local count = GetSlotStackSize(bag, slot)
    local prior = session.existing[id]
    local merged = prior and prior.slot == slot and prior.count + receipt == count
    if not merged and (receipt ~= count or prior or session.existingNames[Normalize(name)]) then
        session.skip = name .. " was kept because the purchase could not be separated from existing stock."
        return
    end

    local uid = Id64ToString(GetItemUniqueId(bag, slot))
    local link
    if uid == "0" then
        if not EVENT_INVENTORY_SINGLE_SLOT_UPDATE or type(GetItemLink) ~= "function" then
            session.skip = name .. " matched, but ESO provided no trackable stack ID."
            return
        end
        link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
        if not link or link == "" then
            session.skip = name .. " matched, but ESO provided no trackable stack link."
            return
        end
    end
    return {merged = merged, slot = slot, id = id, name = name, count = count, uid = uid, kind = kind,
        quality = quality, isRum = isRum, link = link, changes = tavernSlotChanges[slot] or 0}
end

local function SameBoughtFood(item)
    local bag, slot = BAG_BACKPACK, item.slot
    return GetItemId(bag, slot) == item.id and GetSlotStackSize(bag, slot) == item.count
        and GetItemDisplayQuality(bag, slot) == item.quality and not IsItemPlayerLocked(bag, slot)
        and Id64ToString(GetItemUniqueId(bag, slot)) == item.uid
        and (not item.link or ((tavernSlotChanges[slot] or 0) == item.changes
            and GetItemLink(bag, slot, LINK_STYLE_DEFAULT) == item.link))
end

local function MealSceneReady()
    return IsGameplayScene() and not IsConversationActive() and not IsLooting()
        and (not GetInteractionType or not INTERACTION_VENDOR or GetInteractionType() ~= INTERACTION_VENDOR)
end

local function HandleTavernPurchase(item, sessionRevision)
    if sessionRevision ~= tavernRevision or not settings.tavern or IsPvP() then
        return
    end
    if not CanPlay() or mode or pendingMode or not MealSceneReady() or not SameBoughtFood(item) then
        tavernResult = item.name .. " kept because the character was busy or the stack changed."
        return
    end
    local protected = type(IsProtectedFunction) == "function" and IsProtectedFunction("DestroyItem")
    if (protected and type(CallSecureProtected) ~= "function")
        or (not protected and type(DestroyItem) ~= "function") then
        tavernResult = "Disposal unavailable. Purchase kept."
        d(tavernResult)
        return
    end
    if not PlayInteractionEmote("timed", emotes[item.kind], 3000) then
        tavernResult = item.kind .. " emote unavailable. Purchase kept."
        d(tavernResult)
        return
    end
    if item.merged then
        tavernResult = "Meal played, kept merged stack of " .. item.name
        d("Tavern: " .. tavernResult)
        return
    end
    tavernResult = "playing the meal emote for " .. item.name
    local mealRevision = revision
    zo_callLater(function()
        if mealRevision ~= revision or sessionRevision ~= tavernRevision or not settings.tavern
            or IsPvP() or not CanPlay() or not MealSceneReady() or not SameBoughtFood(item) then
            if sessionRevision == tavernRevision then tavernResult = "Meal interrupted or stack changed. Purchase kept." end
            return
        end
        local ok, result
        if protected then
            ok, result = pcall(CallSecureProtected, "DestroyItem", BAG_BACKPACK, item.slot)
        else
            ok, result = pcall(DestroyItem, BAG_BACKPACK, item.slot)
        end
        if not ok or result == false then
            tavernResult = "ESO rejected disposal of " .. item.name
            d("Corpse Loot Emote: " .. tavernResult)
        else
            tavernResult = "Meal played. Requested disposal of " .. item.name
        end
    end, 2500)
end

local function OpenTavernStore()
    tavernRevision = tavernRevision + 1
    tavernSession = nil
    if not settings.tavern or IsPvP() then
        return
    end
    tavernResult = "Shop open, waiting for a purchase"
    tavernSession = {existing = {}, existingNames = {}, receipts = {}, receiptIds = {}, linkedKeys = {}}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemId = GetItemId(BAG_BACKPACK, slot)
        if itemId and itemId > 0 then
            local prior = tavernSession.existing[itemId]
            tavernSession.existing[itemId] = {slot = prior and -1 or slot, count = GetSlotStackSize(BAG_BACKPACK, slot)}
            local name = zo_strformat(SI_UNIT_NAME, GetItemName(BAG_BACKPACK, slot))
            tavernSession.existingNames[Normalize(name)] = true
        end
    end
end

local function IsApprovedMeal(item)
    return item.quality == ITEM_DISPLAY_QUALITY_TRASH or (item.isRum and settings.tavernRum)
        or (item.quality == ITEM_DISPLAY_QUALITY_NORMAL
            and (settings.tavernWhite or settings.tavernAllowed[tostring(item.id)]))
end

local function TavernCheck(stage, fn)
    local ok, reason = pcall(fn)
    if not ok then
        tavernResult = stage .. " failed: " .. tostring(reason):sub(-130)
        d("Tavern: " .. tavernResult)
    end
end

local function CloseTavernStore()
    local session = tavernSession
    tavernSession = nil
    if IsPvP() then
        return
    end
    if not session then return end
    if not next(session.receipts) then
        if settings.tavern then
            tavernResult = "no qualifying merchant receipt recorded"
        end
        return
    end
    tavernResult = "receipt recorded, checking backpack"
    local sessionRevision = tavernRevision
    local function CheckBackpack(retry)
        if sessionRevision ~= tavernRevision or not settings.tavern or IsPvP() then
            return
        end
        local byName, queue = {}, {}
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local item = ReadBoughtFood(slot, session)
            if item then
                byName[item.name] = byName[item.name] == nil and item or false
            end
        end
        if not next(byName) and not session.skip and retry then
            zo_callLater(function() TavernCheck("Backpack", function() CheckBackpack(false) end) end, 750)
            return
        end
        for _, item in pairs(byName) do
            if item then
                if IsApprovedMeal(item) then
                    queue[#queue + 1] = item
                else
                    tavernReview[tostring(item.id)] = item.name
                    local approval = item.isRum and "rum" or tostring(item.id)
                    tavernResult = "kept " .. item.name .. ". Use /tavern allow " .. approval .. " for future purchases."
                    d("Corpse Loot Emote: " .. tavernResult)
                end
            end
        end
        if #queue == 0 and not next(byName) then
            tavernResult = session.skip or "receipt recorded but no matching food or drink stack found"
            d("Corpse Loot Emote: " .. tavernResult)
        end
        table.sort(queue, function(left, right) return left.slot < right.slot end)
        local function Serve(index, retries)
            local purchase = queue[index]
            if not purchase or sessionRevision ~= tavernRevision or not settings.tavern or IsPvP() then return end
            if not CanPlay() or IsLooting() then
                tavernResult = "Busy. Purchase kept."
                return
            end
            if not MealSceneReady() or mode or pendingMode then
                if retries > 0 then
                    tavernResult = "Waiting for gameplay. Close the merchant and dialogue."
                    zo_callLater(function() Serve(index, retries - 1) end, 250)
                else
                    tavernResult = "Menu or emote still active. Purchase kept."
                end
                return
            end
            HandleTavernPurchase(purchase, sessionRevision)
            if queue[index + 1] then
                zo_callLater(function() Serve(index + 1, 20) end, 3200)
            end
        end
        Serve(1, 20)
    end
    zo_callLater(function() TavernCheck("Backpack", function() CheckBackpack(true) end) end, 700)
end

local function CloseStoreAfterMealPurchase(session, receiptKey, receiptId)
    session.autoCloseRevision = (session.autoCloseRevision or 0) + 1
    local request = session.autoCloseRevision
    local function current()
        return tavernSession == session and request == session.autoCloseRevision and settings.tavern and not IsPvP()
    end
    local function watch(remaining)
        if not current() then return end
        if MealSceneReady() then
            CloseTavernStore()
        elseif remaining > 0 then
            zo_callLater(function() watch(remaining - 1) end, 400)
        end
    end
    local function attempt(name, fn, ...)
        if IsProtectedFunction and IsProtectedFunction(name) then
            if CallSecureProtected then pcall(CallSecureProtected, name, ...) end
        elseif fn then
            pcall(fn, ...)
        end
    end
    local function check(retries)
        if not current() then return end
        if MealSceneReady() then CloseTavernStore() return end
        local matched
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local item = ReadBoughtFood(slot, session)
            if item and ((receiptId and receiptId > 0 and item.id == receiptId)
                or Normalize(item.name) == receiptKey) then
                if matched then tavernResult = "Multiple matching stacks. Kept." return end
                matched = item
            end
        end
        if not matched then
            tavernResult = session.skip or ("No stack for " .. receiptKey .. " ID " .. tostring(receiptId))
            if retries > 0 then
                zo_callLater(function() TavernCheck("Stack", function() check(retries - 1) end) end, 450)
            end
            return
        end
        if not IsApprovedMeal(matched) then
            tavernResult = matched.name .. " not approved. Quality " .. tostring(matched.quality)
            return
        end
        if not emotes[matched.kind] or not idleIndex then
            tavernResult = "Missing emote for " .. matched.kind
            return
        end
        tavernResult = "Verified " .. matched.name .. ". Requested shop close."
        attempt("CloseStore", CloseStore)
        zo_callLater(function()
            if not current() then return end
            if MealSceneReady() then CloseTavernStore() return end
            local interaction = GetInteractionType and GetInteractionType()
            tavernResult = "Waiting for merchant exit. Interaction " .. tostring(interaction)
            if INTERACTION_VENDOR and interaction == INTERACTION_VENDOR then
                attempt("EndInteraction", EndInteraction, INTERACTION_VENDOR)
            end
        end, 700)
    end
    zo_callLater(function() watch(30) end, 500)
    zo_callLater(function() TavernCheck("Stack", function() check(5) end) end, 250)
end

local function ConfigureTavern(input)
    local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
    local allow = arg:match("^allow%s+(%d+)$")
    local remove = arg:match("^remove%s+(%d+)$")
    local white = arg == "white" or arg:match("^white%s+on$")
    if arg == "on" or white then
        if not idleIndex or not emotes.eat or not emotes.drink then FindEmotes() end
        if not idleIndex or type(GetItemDisplayQuality) ~= "function" or type(GetItemUniqueId) ~= "function"
            or type(Id64ToString) ~= "function" or type(IsItemPlayerLocked) ~= "function"
            or ITEM_DISPLAY_QUALITY_TRASH == nil or ITEM_DISPLAY_QUALITY_NORMAL == nil
            or not (emotes.eat or emotes.drink) then
            d("Corpse Loot Emote: this client lacks a tavern inventory API or meal emote.")
            return
        end
        settings.tavern = true
        if white then settings.tavernWhite = true end
        if not tavernSession and GetInteractionType and INTERACTION_VENDOR and GetInteractionType() == INTERACTION_VENDOR then
            OpenTavernStore()
        end
        d("Tavern on. White food/drink: " .. (settings.tavernWhite and "on" or "approved only")
            .. ". Verified new qualifying stacks are destroyed after the emote." .. (IsPvP() and " Paused in PvP." or ""))
    elseif arg == "off" then
        settings.tavern = false
        tavernResult = "Tavern disabled. Pending meals cancelled."
        tavernRevision = tavernRevision + 1
        tavernSession = nil
        d("Corpse Loot Emote: tavern disabled.")
    elseif arg == "white off" then
        settings.tavernWhite = false
        tavernRevision = tavernRevision + 1
        d("Corpse Loot Emote: automatic disposal for all white-quality food and drink is off. Individually approved items still qualify.")
    elseif arg == "allow rum" then
        settings.tavernRum = true
        d("Corpse Loot Emote: future verified purchases of Alabaster Honey Rum may now be destroyed.")
    elseif arg == "remove rum" then
        settings.tavernRum = false
        tavernRevision = tavernRevision + 1
        d("Corpse Loot Emote: Alabaster Honey Rum removed from the tavern list.")
    elseif arg == "status" or arg == "" then
        d(string.format("Tavern 1.9.16: %s, white items %s, rum exception %s. Last result: %s.",
            settings.tavern and "on" or "off", settings.tavernWhite and "on" or "off",
            settings.tavernRum and "approved" or "not approved", IsPvP() and "Paused in PvP" or tavernResult))
    elseif allow and tavernReview[allow] then
        settings.tavernAllowed[allow] = true
        d("Corpse Loot Emote: future verified purchases of " .. tavernReview[allow] .. " may now be destroyed.")
    elseif remove then
        settings.tavernAllowed[remove] = nil
        tavernRevision = tavernRevision + 1
        d("Corpse Loot Emote: removed that item from the tavern list.")
    else
        d("Corpse Loot Emote: use /tavern on, off, status, white on, white off, allow rum, remove rum, allow <item ID>, or remove <item ID>.")
    end
end

local function ReportReadiness()
    local moving = "unavailable"
    if type(IsPlayerMoving) == "function" then
        local ok, value = pcall(IsPlayerMoving)
        moving = ok and tostring(value) or "API error"
    end
    local stealth = "unavailable"
    if type(GetUnitStealthState) == "function" then
        local ok, value = pcall(GetUnitStealthState, "player")
        if ok then
            stealth = value == STEALTH_STATE_NONE and value ~= nil and "none" or tostring(value)
        else
            stealth = "API error"
        end
    end
    local activity = pose.label and ("paused for " .. pose.label)
        or not CanPlay() and "combat, mounted or dead"
        or (mode or pendingMode or IsLooting()) and "loot active"
        or not IsGameplayScene() and "paused in menu" or "clear"
    d(string.format("Readiness 1.9.16: loop %s (%d/%d), snow %s, crouch %s (%s), moving %s, stealth %s, activity %s.",
        settings.readiness and "on" or "off", #readinessSequence, #readinessCommands,
        snowReadiness and "on" or shiveringColdIndex and "off" or "unavailable",
        settings.sneakIdle and "on" or "off", crouchIndex and "found" or "missing",
        moving, stealth, activity))
    d("Idle Casual return: " .. (not pose.casual and "unavailable" or settings.casualReturn and "on" or "off"))
    if not pose.hooked then d("Automatic pose detection unavailable. Use /readiness hold.") end
end

local function ResetAutomaticFeatures(restoreDuringConversation)
    bow.reset()
    pose.set(nil)
    contractGestureRevision = contractGestureRevision + 1
    ResetDialogueGestureSession()
    RestoreDialogueCamera(restoreDuringConversation)
    pendingProvisioningPin = false
    tavernRevision = tavernRevision + 1
    tavernSession = nil
    wasSwimming, swimExitTime = false, nil
    resourceCheckAt, resourceEmoteDue, breathlessPlayed = 0, 0, false
    ResetFireIdle()
    readinessDue, sneakStillSince, crouchStartedAt = nil, nil, nil
    lootSession = lootSession + 1
    openedLootKind, receivedLootKind = nil, nil
    recentLootKind, recentLootClosedAt = nil, nil
    lastCorpsePrompt, lastCorpsePromptAt = nil, nil
    deadName, deadAt = nil, nil
    corpseInteractionRevision = corpseInteractionRevision + 1
    revision = revision + 1
    mode = nil
    activeIndex = nil
    pendingMode = nil
end

EVENT_MANAGER:RegisterForEvent(addonName, EVENT_ADD_ON_LOADED, function(_, loadedName)
    if loadedName ~= addonName then
        return
    end
    EVENT_MANAGER:UnregisterForEvent(addonName, EVENT_ADD_ON_LOADED)
    if type(PlayEmoteByIndex) ~= "function"
        or (type(IsProtectedFunction) == "function" and IsProtectedFunction("PlayEmoteByIndex")) then
        d("Corpse Loot Emote: ESO does not allow emote playback on this client.")
        return
    end

    settings = ZO_SavedVars:NewAccountWide("CorpseLootEmoteSaved", 1, nil, {
        command = "",
        chest = "",
        sneakIdle = false,
        bowKneel = true,
        bowCue = true,
        readiness = false,
        casualReturn = false,
        fireSit = true,
        dialogueCamera = true,
        dialogueFreeLook = true,
        dialogueDpadDirect = false,
        dialogueZoom = 125,
        dialogueGestures = true,
        firePins = true,
        fireLocations = {},
        tavern = false,
        tavernRum = false,
        tavernWhite = false,
        tavernAllowed = {},
    })
    SetupTownPersonality()
    FindEmotes()
    pose.install()
    dialogueCameraAvailable = EVENT_CHATTER_BEGIN ~= nil and EVENT_CHATTER_END ~= nil
        and type(SetInteractionUsingInteractCamera) == "function"
        and type(IsInteractionUsingInteractCamera) == "function"
        and not (type(IsProtectedFunction) == "function"
            and IsProtectedFunction("SetInteractionUsingInteractCamera"))
    dialogueFreeAvailable = type(SetGameCameraUIMode) == "function"
        and not (type(IsProtectedFunction) == "function" and IsProtectedFunction("SetGameCameraUIMode"))
    if dialogueCameraAvailable then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CHATTER_BEGIN, KeepDialogueCamera)
        if EVENT_CONVERSATION_UPDATED then
            EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CONVERSATION_UPDATED, KeepDialogueCamera)
        end
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CHATTER_END, EndDialogueCamera)
    end
    if type(ZO_PreHook) == "function" and type(SelectChatterOption) == "function"
        and type(IsPlayerMoving) == "function" and type(GetInteractionType) == "function"
        and INTERACTION_CONVERSATION ~= nil and INTERACTION_NONE ~= nil
        and not (type(IsProtectedFunction) == "function" and IsProtectedFunction("SelectChatterOption")) then
        dialogueGestureHooked = pcall(ZO_PreHook, "SelectChatterOption", OnDialogueOptionSelected)
    end
    if type(IsPlayerMoving) == "function" and type(GetInteractionType) == "function" then
        local gestureEvents = addonName .. "DialogueGestures"
        if EVENT_CHATTER_BEGIN then
            EVENT_MANAGER:RegisterForEvent(gestureEvents, EVENT_CHATTER_BEGIN, function()
                local body = type(GetChatterGreeting) == "function" and GetChatterGreeting()
                OnDialogueLineChanged(nil, type(body) == "string" and body or nil)
            end)
        end
        if EVENT_CONVERSATION_UPDATED then
            EVENT_MANAGER:RegisterForEvent(gestureEvents, EVENT_CONVERSATION_UPDATED, OnDialogueLineChanged)
        end
        if EVENT_CHATTER_END then
            EVENT_MANAGER:RegisterForEvent(gestureEvents, EVENT_CHATTER_END, EndDialogueGestureSession)
        end
    end
    RegisterFirePins()
    if firePinId and EVENT_CRAFTING_STATION_INTERACT and CRAFTING_TYPE_PROVISIONING then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CRAFTING_STATION_INTERACT, function(_, craftType)
            if craftType == CRAFTING_TYPE_PROVISIONING and not IsPvP() then
                pendingProvisioningPin = settings.firePins and not SaveFirePin()
                    and EVENT_END_CRAFTING_STATION_INTERACT ~= nil
            end
        end)
        if EVENT_END_CRAFTING_STATION_INTERACT then
            EVENT_MANAGER:RegisterForEvent(addonName, EVENT_END_CRAFTING_STATION_INTERACT, function(_, craftType)
                if craftType == CRAFTING_TYPE_PROVISIONING and pendingProvisioningPin then
                    pendingProvisioningPin = false
                    SaveFirePin()
                end
            end)
        end
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_ACTIVATED, RefreshCharacterIdle)
    if EVENT_QUEST_ADDED and type(GetJournalQuestInfo) == "function" then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_QUEST_ADDED, OnContractAccepted)
    end
    if SLASH_COMMANDS then
        SLASH_COMMANDS["/dialoguedpad"] = function(input)
            if IsPvP() then
                d("Corpse Loot Emote: dialogue camera and controls are paused in PvP.")
                return
            end
            local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
            local available = InstallDialogueDpadNavigation()
            if arg == "on" or arg == "off" then
                settings.dialogueDpadDirect = arg == "on" and available
                dialogueLastDpadDirection = 0
                dialogueDpadPressCount = 0
            end
            d(string.format("Dialogue navigation 1.9.16: %s. D-pad presses seen: %d. Use /dialoguedpad off for stick navigation.",
                not available and "D-pad mode unavailable"
                    or settings.dialogueDpadDirect and "D-pad mode on" or "stick navigation on",
                dialogueDpadPressCount))
        end
        SLASH_COMMANDS["/petswap"] = function(input)
            if IsPvP() then
                d("Corpse Loot Emote: pet and camera binding changes are paused in PvP.")
                return
            end
            CorpseLootEmote_ConfigurePetSwap(input)
        end
        SLASH_COMMANDS["/dialoguegesture"] = function(input)
            local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
            if arg == "on" or arg == "off" then
                settings.dialogueGestures = arg == "on"
                dialogueGestureRevision = dialogueGestureRevision + 1
                if settings.dialogueGestures and IsConversationActive()
                    and dialogueGestureNpc and GetDialogueNpcName() == dialogueGestureNpc then
                    StartOccasionalDialogueGestures()
                else
                    EVENT_MANAGER:UnregisterForUpdate(dialogueGestureUpdate)
                end
            end
            d(string.format("Dialogue gestures: %s, %d gesture steps. Choice hook: %s; dialogue updates: %s.",
                settings.dialogueGestures and "on" or "off", #dialogueGestures,
                dialogueGestureHooked and "available" or "unavailable",
                EVENT_CONVERSATION_UPDATED and "available" or "unavailable"))
        end
        SLASH_COMMANDS["/dialoguecamera"] = function(input)
            if IsPvP() then
                d("Corpse Loot Emote: dialogue camera and controls are paused in PvP.")
                return
            end
            if not dialogueCameraAvailable then
                d("Corpse Loot Emote: dialogue camera control is unavailable on this client.")
                return
            end
            local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
            if arg == "on" or arg == "off" then
                settings.dialogueCamera = arg == "on"
                if not settings.dialogueCamera then
                    RestoreDialogueCamera(true)
                elseif IsConversationActive() then
                    KeepDialogueCamera()
                end
            elseif arg == "reset" then
                RestoreDialogueCamera(false, true)
                d("Corpse Loot Emote: camera reset queued. Close chat to return to gameplay.")
                return
            elseif arg == "zoom off" or arg:match("^zoom %d+$") then
                local amount = arg == "zoom off" and 100 or tonumber(arg:match("%d+"))
                if amount < 100 or amount > 200 then
                    d("Corpse Loot Emote: dialogue zoom must be between 100 and 200 percent.")
                    return
                end
                RestoreDialogueDistance()
                settings.dialogueZoom = amount
                if settings.dialogueCamera and IsConversationActive() then
                    KeepDialogueCamera()
                end
            elseif arg == "free on" or arg == "free off" then
                settings.dialogueFreeLook = arg == "free on"
                if not settings.dialogueFreeLook then
                    ReleaseDialogueFreeLook(true)
                elseif settings.dialogueCamera and IsConversationActive() then
                    KeepDialogueCamera()
                end
            end
            d("Corpse Loot Emote: keep gameplay camera "
                .. (settings.dialogueCamera and "on" or "off")
                .. ", free look " .. (dialogueFreeAvailable and (settings.dialogueFreeLook and "on" or "off")
                    or "unavailable") .. ", dialogue distance " .. settings.dialogueZoom .. "%.")
        end
        SLASH_COMMANDS["/firepins"] = function(input)
            if not firePinId then
                d("Corpse Loot Emote: map pins are unavailable on this client.")
                return
            end
            local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
            if arg == "on" or arg == "off" then
                settings.firePins = arg == "on"
                ZO_WorldMap_SetCustomPinEnabled(firePinId, settings.firePins)
                ZO_WorldMap_RefreshCustomPinsOfType(firePinId)
            elseif arg == "mark" then
                if not settings.firePins or MapIsShowing() then
                    d("Corpse Loot Emote: enable fire pins and close the map before marking your current spot.")
                elseif SaveFirePin() then
                    d("Corpse Loot Emote: " .. firePinResult .. ".")
                else
                    d("Corpse Loot Emote: could not mark your current spot. " .. firePinResult .. ".")
                end
                return
            end
            local count = 0
            for _, pins in pairs(settings.fireLocations) do
                count = count + #pins
            end
            local mapPins = settings.fireLocations[tostring(GetCurrentMapId())] or {}
            d(string.format("Fire pins 1.9.16: %s, %d on current map, %d total. Last: %s.",
                settings.firePins and "on" or "off", #mapPins, count, firePinResult))
        end
        SLASH_COMMANDS["/firesit"] = function(input)
            local arg = (input or ""):match("^%s*(.-)%s*$"):lower()
            if arg == "on" or arg == "off" then
                settings.fireSit = arg == "on"
                if not settings.fireSit then
                    if firePhase and idleIndex and not IsPvP() and CanPlay() and not IsPlayerMoving() and IsGameplayScene() then
                        TryPlayEmote(idleIndex)
                    end
                    ResetFireIdle()
                end
                RefreshCharacterIdle()
            end
            d(string.format("Fire idle: %s. Warm Hands: %s. Ground sits: %d/6. Fire prompt: %s.",
                settings.fireSit and "on" or "off", fireWarmHandsIndex and "available" or "unavailable",
                #fireSitEmotes, GetFirePrompt() or "none"))
        end
        SLASH_COMMANDS["/tavern"] = ConfigureTavern
        SLASH_COMMANDS["/readiness"] = function(input)
            local arg = (input or ""):match("^%s*(%S*)%s*$")
            arg = arg and arg:lower()
            if arg == "lean" then
                pose.lean()
            elseif arg == "hold" then
                pose.set("manual")
                d("Idle animations paused until movement or /readiness resume.")
            elseif arg == "resume" then
                pose.set(nil)
                d("Manual pause cleared. The normal idle timer will restart.")
            elseif arg == "on" then
                pose.set(nil)
                needsFirstReadinessEmote = true
                settings.readiness = snowReadiness or #readinessSequence > 0
                settings.sneakIdle = crouchIndex ~= nil
                if not RefreshCharacterIdle() then
                    settings.readiness, settings.sneakIdle = false, false
                    ReportReadiness()
                    return
                end
                d(string.format("Corpse Loot Emote: %d of %d readiness emotes available. Sneak idle %s.",
                    #readinessSequence, #readinessCommands, settings.sneakIdle and "on" or "unavailable"))
            elseif arg == "off" then
                settings.readiness, settings.sneakIdle = false, false
                snowReadiness = false
                RefreshCharacterIdle()
                d("Corpse Loot Emote: readiness and sneak idle disabled.")
            elseif arg == "casual" then
                if not pose.casual or #readinessSequence == 0 then
                    d("Idle Casual or readiness emotes unavailable. No changes.")
                    return
                end
                local old = settings.readiness
                settings.readiness = true
                if not RefreshCharacterIdle() then
                    settings.readiness = old
                    d("Readiness unavailable. No changes.")
                    return
                end
                settings.casualReturn, snowReadiness = true, false
                needsFirstReadinessEmote = true
                d("Readiness on. Returning to Idle Casual between gestures. /readiness normal to undo.")
            elseif arg == "snow" or arg == "normal" then
                if arg == "normal" then settings.casualReturn = false end
                pose.casualDue = nil
                if arg == "snow" and not shiveringColdIndex then
                    d("Corpse Loot Emote: Shivering Cold is unavailable on this client.")
                    return
                end
                snowReadiness = arg == "snow"
                readinessDue = nil
                if snowReadiness then
                    local wasEnabled = settings.readiness
                    settings.readiness = true
                    if not RefreshCharacterIdle() then
                        settings.readiness = wasEnabled
                        snowReadiness = false
                        d("Corpse Loot Emote: readiness is unavailable on this client.")
                        return
                    end
                end
                d(snowReadiness and "Corpse Loot Emote: readiness set to Shivering Cold."
                    or "Corpse Loot Emote: readiness set to the normal rotation.")
            elseif arg == "test" or arg == "crouch" then
                local index = arg == "crouch" and crouchIndex or nil
                if arg == "test" then
                    index = snowReadiness and shiveringColdIndex or readinessSequence[1]
                end
                if not index then
                    d("Corpse Loot Emote: test emote missing from the client's emote list.")
                    return
                end
                d("Corpse Loot Emote: close chat and stand still for the test.")
                zo_callLater(function()
                    if not CanPlay() or IsLooting() or not IsGameplayScene() then
                        d("Corpse Loot Emote: test needs you on foot and out of combat with menus closed.")
                    elseif not TryPlayEmote(index) then
                        d("Corpse Loot Emote: ESO rejected the test emote.")
                    end
                end, 1800)
            elseif arg == "status" or arg == "" then
                ReportReadiness()
            else
                d("Corpse Loot Emote: use /readiness on, off, lean, hold, resume, snow, casual, normal, status, test, or crouch.")
            end
        end
        SLASH_COMMANDS["/bowkneel"] = function(input)
            local arg = (input or ""):lower():match("^%s*(.-)%s*$")
            if arg == "on" or arg == "off" then
                settings.bowKneel = arg == "on"
                if settings.bowKneel then settings.sneakIdle = true end
                RefreshCharacterIdle()
            elseif arg == "quiet" or arg == "cue" then
                settings.bowCue = arg == "cue"
            end
            d("Bow kneel 1.9.16: " .. (settings.bowKneel and "on" or "off") ..
              ", sneak idle " .. (settings.sneakIdle and "on" or "off") ..
              ", /kneel " .. (emotes.chest and "found" or "missing") ..
              ", cue " .. (settings.bowCue and "on" or "off") .. ". /bowkneel on/off/cue/quiet")
        end
        SLASH_COMMANDS["/sneakidle"] = function(input)
            local arg = (input or ""):match("^%s*(%S*)%s*$")
            arg = arg and arg:lower()
            if arg == "on" then
                settings.sneakIdle = true
                if crouchIndex and RefreshCharacterIdle() then
                    d("Corpse Loot Emote: sneak idle enabled.")
                else
                    settings.sneakIdle = false
                    d("Corpse Loot Emote: /crouch or a required sneak API is unavailable.")
                end
            elseif arg == "off" then
                settings.sneakIdle = false
                RefreshCharacterIdle()
                d("Corpse Loot Emote: sneak idle disabled.")
            else
                d("Corpse Loot Emote: use /sneakidle on or /sneakidle off.")
            end
        end
        SLASH_COMMANDS["/corpselootemote"] = function(input)
            local first, rest = (input or ""):match("^%s*(%S*)%s*(.-)%s*$")
            first = first:lower()
            local kind = "corpse"
            local settingKey = "command"
            local override = first
            if first == "status" then
                d(string.format("Corpse Loot Emote 1.9.16: Tribute emote %s. Last loot: %s.",
                    emotes.corpse and "found" or "missing", lootEmoteStatus))
                if IsPvP() then
                    d("Corpse Loot Emote: only readiness and sneak idle are available in PvP.")
                end
                return
            elseif first == "door" or first == "hatch" or first == "trapdoor" then
                d("Corpse Loot Emote: doors and hatches use ESO's built-in animations.")
                return
            elseif first == "chest" then
                kind = first
                settingKey = first
                override = rest
            elseif first == "corpse" then
                override = rest
            end
            if kind == "corpse" and override:lower() == "on" then override = "default" end
            if override ~= "" then
                StopEmote()
                settings[settingKey] = override == "default" and "" or override
                FindEmotes()
                RefreshCharacterIdle()
            end
            if emotes[kind] and idleIndex then
                StartEmote("timed", emotes[kind], autoLootDurationMs)
            else
                d("Corpse Loot Emote: emote unavailable for " .. kind .. ". Use /corpselootemote " .. kind .. " /emote to choose one.")
            end
        end
    end

    if EVENT_INVENTORY_SINGLE_SLOT_UPDATE then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot)
            if bag == BAG_BACKPACK and not IsPvP() then
                tavernSlotChanges[slot] = (tavernSlotChanges[slot] or 0) + 1
            end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_OPEN_STORE, OpenTavernStore)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CLOSE_STORE, CloseTavernStore)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_BUY_RECEIPT, function(_, name, entryType, quantity, money,
        _, _, firstSpecialQuantity, _, _, secondSpecialQuantity)
        if tavernSession and entryType == STORE_ENTRY_TYPE_ITEM and quantity > 0 and money > 0
            and (firstSpecialQuantity or 0) == 0 and (secondSpecialQuantity or 0) == 0 and not IsPvP() then
            tavernResult = "Receipt received, checking purchase"
            TavernCheck("Receipt", function()
                local receiptName = name
                local receiptId
                if name:find("|H", 1, true) and type(GetItemLinkItemId) == "function" then
                    receiptId = GetItemLinkItemId(name)
                    if type(GetItemLinkName) == "function" then
                        receiptName = GetItemLinkName(name)
                    end
                end
                local key = Normalize(zo_strformat(SI_UNIT_NAME, receiptName))
                if key == "" then tavernResult = "Empty receipt name" return end
                local lookupOK = pcall(function()
                    if (not receiptId or receiptId <= 0) and type(GetNumStoreItems) == "function"
                        and type(GetStoreEntryInfo) == "function" and type(GetStoreItemLink) == "function"
                        and type(GetItemLinkItemId) == "function" then
                        for index = 1, GetNumStoreItems() do
                            local _, entryName = GetStoreEntryInfo(index)
                            local link = GetStoreItemLink(index, LINK_STYLE_DEFAULT)
                            local linkName = link and link ~= "" and type(GetItemLinkName) == "function" and GetItemLinkName(link)
                            if Normalize(zo_strformat(SI_UNIT_NAME, entryName or "")) == key
                                or (linkName and Normalize(zo_strformat(SI_UNIT_NAME, linkName)) == key) then
                                local id = link and link ~= "" and GetItemLinkItemId(link)
                                if id and id > 0 then
                                    if receiptId and receiptId ~= id then
                                        receiptId = nil
                                        break
                                    end
                                    receiptId = id
                                end
                            end
                        end
                    end
                end)
                if not lookupOK then receiptId = nil end
                tavernSession.receipts[key] = (tavernSession.receipts[key] or 0) + quantity
                if receiptId and receiptId > 0 then
                    tavernSession.linkedKeys[key] = true
                    tavernSession.receiptIds[receiptId] = (tavernSession.receiptIds[receiptId] or 0) + quantity
                end
                tavernResult = "Recorded " .. key .. ". Waiting for inventory."
                CloseStoreAfterMealPurchase(tavernSession, key, receiptId)
            end)
        end
    end)

    if EVENT_CLIENT_INTERACT_RESULT and CLIENT_INTERACT_RESULT_SUCCESS ~= nil then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_CLIENT_INTERACT_RESULT, OnCorpseInteraction)
    end
    if EVENT_RETICLE_TARGET_CHANGED then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_RETICLE_TARGET_CHANGED, function()
            if not IsPvP() then
                RememberCorpsePrompt(GetFrameTimeMilliseconds())
            end
        end)
    end
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_LOOT_UPDATED, function()
        if IsPvP() then return end
        local kind = GetLootKind() or openedLootKind
        if not IsLooting() then
            if kind == "corpse" then
                recentLootKind, recentLootClosedAt = kind, GetFrameTimeMilliseconds()
            end
            return
        end
        if not kind then
            return
        end
        openedLootKind = kind
        recentLootKind, recentLootClosedAt = nil, nil
        lootEmoteStatus = kind .. " loot window detected"
        local session = lootSession
        zo_callLater(function()
            if session == lootSession and not IsPvP() and IsLooting() and emotes[kind] and mode ~= "menu" then
                if pendingMode == "timed" then
                    StopEmote()
                end
                StartEmote("menu", emotes[kind])
            end
        end, 200)
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_LOOT_RECEIVED, function(_, _, _, _, _, _, isSelf, isPickpocket)
        if isSelf and not isPickpocket then
            OnLoot()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_MONEY_UPDATE, function(_, newMoney, oldMoney, reason)
        if newMoney > oldMoney and reason == CURRENCY_CHANGE_REASON_LOOT then
            OnLoot()
        end
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_LOOT_CLOSED, function()
        if IsPvP() then
            return
        end
        lootSession = lootSession + 1
        local didPlay = mode == "menu"
        local kind = receivedLootKind
        -- Fast auto-loot can close before the menu timer or the sheathe callback runs.
        if not kind and not didPlay and openedLootKind == "corpse" then
            kind = "corpse"
        end
        if kind == "corpse" or openedLootKind == "corpse" then
            corpseInteractionRevision = corpseInteractionRevision + 1
        end
        if not didPlay and not kind then
            if openedLootKind then
                recentLootKind, recentLootClosedAt = openedLootKind, GetFrameTimeMilliseconds()
            end
        else
            recentLootKind, recentLootClosedAt = nil, nil
        end
        openedLootKind, receivedLootKind = nil, nil
        if didPlay or pendingMode == "menu" then
            StopEmote()
        end
        if kind and not didPlay and mode ~= "timed" and not pendingMode then
            local closedSession = lootSession
            zo_callLater(function()
                if closedSession == lootSession and not IsPvP() and not mode and not pendingMode then
                    StartEmote("timed", emotes[kind], autoLootDurationMs)
                end
            end, 150)
        end
    end)
    EVENT_MANAGER:RegisterForEvent(addonName, EVENT_PLAYER_DEACTIVATED, function()
        ResetAutomaticFeatures()
        EVENT_MANAGER:UnregisterForUpdate(idleUpdateName)
    end)
    if EVENT_DUEL_COUNTDOWN then
        EVENT_MANAGER:RegisterForEvent(addonName, EVENT_DUEL_COUNTDOWN, function()
            ResetAutomaticFeatures(true)
        end)
    end
end)
