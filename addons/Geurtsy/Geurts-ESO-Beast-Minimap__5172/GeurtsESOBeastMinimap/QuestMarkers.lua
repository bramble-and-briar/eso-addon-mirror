GeurtsESOBeastQuestMarkers = {}
local markers = GeurtsESOBeastQuestMarkers
local trace = GeurtsESOBeastLog.For("Minimap", "QuestMarkers")
local assetRoot = "/GeurtsESOBeastMinimap/"
local compassMarkerSize = 32
local questFamilies = {
    {name = "QUEST_", texturePrefix = "quest", assistedDrawLevel = 9, trackedDrawLevel = 15},
    {name = "QUEST_REPEATABLE_", texturePrefix = "repeatableQuest", assistedDrawLevel = 12, trackedDrawLevel = 18},
    {name = "QUEST_ZONE_STORY_", texturePrefix = "zoneStoryQuest", assistedDrawLevel = 13, trackedDrawLevel = 18},
}
local focusedStyle = {icon = assetRoot .. "QuestReticleGreen.dds", color = {0.25, 1, 0.42, 1}}
local otherStyle = {icon = assetRoot .. "QuestReticleRed.dds", color = {1, 0.27, 0.24, 1}}
local availableStyle = {icon = assetRoot .. "QuestAvailable.dds", color = {1, 0.84, 0.20, 1}}
local repeatableOfferStyle = {icon = assetRoot .. "QuestAvailableBlue.dds", color = {0.24, 0.62, 1, 1}}

local endingPinTypes = {}
local pinStyles = {}
local offerPinTypes = {}
local compassDrawLevels = {}
local texturesStyled = false
local compassStyled = false
local floatingArtInstalled = false

function markers.Category(level, ending, pinType)
    if level == TRACKING_LEVEL_ASSISTED or level == TRACKING_LEVEL_TRACKED then return "quest" end
    if pinType and endingPinTypes[pinType] ~= nil then ending = endingPinTypes[pinType] end
    return ending and "questTurnIn" or "questInProgress"
end

local function Style(level, category, repeatable)
    if category == "questAvailable" then return repeatable and repeatableOfferStyle or availableStyle end
    return level == TRACKING_LEVEL_ASSISTED and focusedStyle or otherStyle
end

function markers.Icon(level, category, repeatable)
    return Style(level, category, repeatable).icon
end

function markers.Color(level, category)
    return unpack(Style(level, category).color)
end

local function SetCompassDescriptions(descriptions, questIndex, objective, ending, value)
    local description = GetJournalQuestConditionInfo(questIndex, objective.stepIndex, objective.conditionIndex, false)
    if description and description ~= "" then descriptions[description] = value end
    description = GetJournalQuestConditionInfo(questIndex, objective.stepIndex, objective.conditionIndex, true)
    if description and description ~= "" then descriptions[description] = value end
    if ending then
        description = GetJournalQuestEnding(questIndex)
        if description and description ~= "" then descriptions[description] = value end
    end
end

function markers.GetFocusedCompassDistance(quest)
    local compass = ZO_CompassContainer
    if not compass or not compass.GetCenterOveredPinInfo or quest.level ~= TRACKING_LEVEL_ASSISTED
        or not quest.pinType or not quest.stepIndex or not quest.conditionIndex then return end
    local pinType = GetQuestPinTypeForTrackingLevel(quest.pinType, quest.level)
    if not compassDrawLevels[pinType] then return end
    local pinCount = compass:GetNumCenterOveredPins()
    if pinCount == 0 then return end

    local descriptions = quest.compassDescriptions
    if not descriptions then
        descriptions = {}
        local ending = endingPinTypes[pinType]
        SetCompassDescriptions(descriptions, quest.index, quest, ending, true)
        for _, objective in ipairs(quest.objectives or {}) do
            if objective.pinType and objective.stepIndex and objective.conditionIndex
                and (objective.stepIndex ~= quest.stepIndex or objective.conditionIndex ~= quest.conditionIndex)
                and GetQuestPinTypeForTrackingLevel(objective.pinType, quest.level) == pinType then
                SetCompassDescriptions(descriptions, quest.index, objective, ending, nil)
            end
        end
        quest.compassDescriptions = descriptions
    end
    if not next(descriptions) then return end

    -- Centered pins expose a type and description, without a quest or condition index.
    local distance
    for index = 1, pinCount do
        local description, candidateType, centimeters, _, _, suppressed = compass:GetCenterOveredPinInfo(index)
        if not suppressed and candidateType == pinType and descriptions[description]
            and type(centimeters) == "number" and centimeters >= 0 and centimeters < math.huge then
            if distance and distance ~= centimeters then return end
            distance = centimeters
        end
    end
    if distance then return distance / 100 end
end

local function RegisterQuestPinStyles()
    for _, family in ipairs(questFamilies) do
        for _, stage in ipairs({"CONDITION", "OPTIONAL_CONDITION", "ENDING"}) do
            for _, prefix in ipairs({"", "TRACKED_", "ASSISTED_"}) do
                local pinType = _G["MAP_PIN_TYPE_" .. prefix .. family.name .. stage]
                if pinType then
                    local ending = stage == "ENDING"
                    endingPinTypes[pinType] = ending
                    pinStyles[pinType] = prefix == "ASSISTED_" and focusedStyle or otherStyle
                    if prefix ~= "" then
                        compassDrawLevels[pinType] = prefix == "ASSISTED_"
                            and family.assistedDrawLevel or family.trackedDrawLevel
                    end
                end
            end
        end
    end
    for _, pinType in pairs({MAP_PIN_TYPE_QUEST_OFFER, MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE,
            MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY, MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY}) do
        pinStyles[pinType] = pinType == MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE and repeatableOfferStyle or availableStyle
        offerPinTypes[pinType] = true
    end
end

local function FloatingArt(texture, icon)
    if type(texture) == "string" and texture:lower():match("^/?esoui/art/floatingmarkers/") then
        return icon
    end
    return texture
end

local function InstallFloatingArt()
    if floatingArtInstalled then return true end
    local register = SetFloatingMarkerInfo
    if type(register) ~= "function"
        or (IsPrivateFunction and IsPrivateFunction("SetFloatingMarkerInfo"))
        or (IsProtectedFunction and IsProtectedFunction("SetFloatingMarkerInfo")) then return false end

    -- ESO registers these pins on player activation. Forward each original call exactly once.
    SetFloatingMarkerInfo = function(...)
        local pinType, size, primary, secondary = ...
        local style = pinStyles[pinType]
        if style then
            local first = FloatingArt(primary, style.icon)
            local second = FloatingArt(secondary, style.icon)
            if first ~= primary or second ~= secondary then
                if select("#", ...) < 4 then return register(pinType, size, first) end
                return register(pinType, size, first, second, select(5, ...))
            end
        end
        return register(...)
    end
    floatingArtInstalled = true
    return true
end

local function RedirectQuestTextures()
    if not RedirectTexture then return end
    -- ESO uses compass textures on the world map too. Floating markers have their own textures.
    local compassFolder = "esoui/art/compass/"
    for _, folder in ipairs({compassFolder, "esoui/art/floatingmarkers/"}) do
        for _, family in ipairs(questFamilies) do
            local stem = folder .. family.texturePrefix
            for _, suffix in ipairs({"_icon_assisted", "_icon_door_assisted"}) do
                RedirectTexture(stem .. suffix .. ".dds", focusedStyle.icon)
            end
            for _, suffix in ipairs({"_icon", "_icon_door"}) do
                RedirectTexture(stem .. suffix .. ".dds", otherStyle.icon)
            end
            local offerStyle = family.name == "QUEST_REPEATABLE_" and repeatableOfferStyle or availableStyle
            RedirectTexture(stem .. "_available_icon.dds", offerStyle.icon)
            if folder == compassFolder then
                RedirectTexture(stem .. "_assistedAreaPin.dds", focusedStyle.icon)
                RedirectTexture(stem .. "_areaPin.dds", otherStyle.icon)
            end
        end
        RedirectTexture(folder .. "zoneStoryQuest_available_icon_door.dds", availableStyle.icon)
    end
    RedirectTexture(compassFolder .. "zoneStoryQuest_available_icon_areaPin.dds", availableStyle.icon)
end

local function ApplyWorldMapStyles()
    local pinData = ZO_MapPin and ZO_MapPin.PIN_DATA
    if not pinData then return end
    for pinType, style in pairs(pinStyles) do
        if pinData[pinType] then pinData[pinType].texture = style.icon end
    end
end

local function SetCompassPinStyle(compass, pinType, icon, layer, drawLevel)
    -- Use one texture for all variants, with constant scale and alpha at every distance.
    compass:SetPinInfo(pinType, compassMarkerSize, icon, icon, icon, icon, icon,
        true, false, COMPASS_PIN_NO_MAX_DISTANCE,
        1, 1, 0, 200,
        1, 1, 0, 85,
        "", "", "", layer, drawLevel)
end

local function ApplyCompassStyles()
    if compassStyled then return end
    local compass = ZO_CompassContainer
    if not compass or not compass.SetPinInfo then return end

    for pinType, drawLevel in pairs(compassDrawLevels) do
        SetCompassPinStyle(compass, pinType, pinStyles[pinType].icon, DL_TEXT, drawLevel)
    end
    for pinType in pairs(offerPinTypes) do
        local zoneSuggestion = pinType == MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY
        SetCompassPinStyle(compass, pinType, pinStyles[pinType].icon, zoneSuggestion and DL_TEXT or DL_OVERLAY,
            zoneSuggestion and 8 or 4)
    end
    if MAP_PIN_TYPE_PLAYER_WAYPOINT then
        SetCompassPinStyle(compass, MAP_PIN_TYPE_PLAYER_WAYPOINT,
            "/esoui/art/compass/Target_Blue_Square.dds", DL_OVERLAY, 129)
    end
    compassStyled = true
end

function markers.ApplyNativeStyles()
    -- The compass and map use session-wide artwork overrides.
    if not texturesStyled then
        ApplyWorldMapStyles()
        if SecurePostHook and COMPASS and COMPASS.OnAreaAnimationStarted then
            SecurePostHook(COMPASS, "OnAreaAnimationStarted", function(_, timeline)
                local style = pinStyles[timeline.pinType]
                if IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown and style and timeline.pin then
                    timeline.pin:SetTexture(style.icon)
                end
            end)
        end
        texturesStyled = true
    end
    ApplyCompassStyles()
end

local function GetMapTargetQuest()
    local ping = ZO_WorldMap_GetQuestPingData()
    if ping and IsValidQuestIndex(ping.questIndex) then return ping.questIndex, ping end

    local trackedQuest
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local level = GetTrackingLevel(TRACK_TYPE_QUEST, index, 0)
            if level == TRACKING_LEVEL_ASSISTED then return index end
            if level == TRACKING_LEVEL_TRACKED and not trackedQuest then trackedQuest = index end
        end
    end
    return trackedQuest
end

local function FindMapTargetControl(pinManager, questPins, questIndex, ping, playerX, playerY)
    ZO_ClearNumericallyIndexedTable(questPins)
    pinManager:AddPinsToArray(questPins, "quest", questIndex)
    local target, nearestDistance
    for _, pin in ipairs(questPins) do
        local control = pin:GetControl()
        if not control:IsHidden() and (not ping or pin:DoesQuestDataMatchQuestPingData()) then
            local x, y = pin:GetNormalizedPosition()
            local distance = (x - playerX)^2 + (y - playerY)^2
            if not nearestDistance or distance < nearestDistance then
                target, nearestDistance = control, distance
            end
        end
    end
    return target
end

local function InitializeWorldMapQuestOverlays()
    local updateName = "GeurtsESOBeastWorldMapQuestLine"
    local line, lastPlayer, lastTarget
    local questPins, areaReticles = {}, {}
    local visibleAreaCount = 0

    local function HideLine()
        if line then line:SetHidden(true) end
    end

    local function HideUnusedAreaReticles(count)
        for index = count + 1, visibleAreaCount do areaReticles[index]:SetHidden(true) end
        visibleAreaCount = count
    end

    local function UpdateAreaReticles(pinManager)
        ZO_ClearNumericallyIndexedTable(questPins)
        pinManager:AddPinsToArray(questPins, "quest")
        local count = 0
        for _, pin in ipairs(questPins) do
            local control = pin:GetControl()
            local style = pinStyles[pin:GetPinType()]
            if style and not control:IsHidden() and pin:GetBlobPinControl() and not pin:ShouldShowPin() then
                count = count + 1
                local reticle = areaReticles[count]
                if not reticle then
                    reticle = WINDOW_MANAGER:CreateControl(nil, control, CT_TEXTURE)
                    reticle:SetDrawTier(DT_HIGH)
                    reticle:SetDrawLayer(DL_CONTROLS)
                    reticle:SetDimensions(24, 24)
                    reticle:SetMouseEnabled(false)
                    areaReticles[count] = reticle
                end
                -- Keep ESO's search circle and its original mouse hit area.
                if reticle.pinControl ~= control then
                    reticle:SetParent(control)
                    reticle:ClearAnchors()
                    reticle:SetAnchor(CENTER, control, CENTER)
                    reticle.pinControl = control
                end
                if reticle.icon ~= style.icon then
                    reticle:SetTexture(style.icon)
                    reticle.icon = style.icon
                end
                reticle:SetHidden(false)
            end
        end
        HideUnusedAreaReticles(count)
    end

    local function UpdateLine(pinManager)
        local playerPin = pinManager:GetPlayerPin()
        local player = playerPin and playerPin:GetControl()
        if not player or player:IsHidden() then HideLine() return end

        local offers = GeurtsESOBeastQuestOffers
        local target = offers and offers.GetSelectedWorldMapControl()
        if not target then
            local questIndex, ping = GetMapTargetQuest()
            if not questIndex then HideLine() return end
            local playerX, playerY = playerPin:GetNormalizedPosition()
            target = FindMapTargetControl(pinManager, questPins, questIndex, ping, playerX, playerY)
        end
        if not target then HideLine() return end

        if not line then
            line = WINDOW_MANAGER:CreateControl(updateName, ZO_WorldMapContainer, CT_LINE)
            line:SetDrawLayer(DL_CONTROLS)
            line:SetMouseEnabled(false)
            line:SetThickness(3)
            line:SetColor(unpack(focusedStyle.color))
        end
        if player ~= lastPlayer or target ~= lastTarget then
            -- The native pins already move and scale with the map.
            line:ClearAnchors()
            line:SetAnchor(TOPLEFT, player, CENTER)
            line:SetAnchor(BOTTOMRIGHT, target, CENTER)
            lastPlayer, lastTarget = player, target
        end
        line:SetHidden(false)
    end

    local function HideOverlays()
        HideLine()
        HideUnusedAreaReticles(0)
    end

    local function UpdateOverlays()
        local pinManager = ZO_WorldMap_GetPinManager()
        if not pinManager then HideOverlays() return end
        UpdateAreaReticles(pinManager)
        UpdateLine(pinManager)
    end

    local function OnSceneStateChanged(_, newState)
        if newState == SCENE_SHOWN then
            UpdateOverlays()
            EVENT_MANAGER:RegisterForUpdate(updateName, 100, UpdateOverlays)
        elseif newState == SCENE_HIDING then
            EVENT_MANAGER:UnregisterForUpdate(updateName)
            HideOverlays()
        end
    end

    SCENE_MANAGER:GetScene("worldMap"):RegisterCallback("StateChange", OnSceneStateChanged)
    SCENE_MANAGER:GetScene("gamepad_worldMap"):RegisterCallback("StateChange", OnSceneStateChanged)
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", HideOverlays)
end

function markers.Initialize()
    RegisterQuestPinStyles()
    local installed = InstallFloatingArt()
    trace.Event("initialize-art", "native-registration", installed, "redirect-supported", RedirectTexture ~= nil)
    RedirectQuestTextures()
    InitializeWorldMapQuestOverlays()
    markers.usesFixedReticles = true
end
