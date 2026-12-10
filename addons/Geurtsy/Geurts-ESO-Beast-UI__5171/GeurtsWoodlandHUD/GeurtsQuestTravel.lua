local hud = GeurtsESOBeast.hud
local trace = GeurtsESOBeast.log.For("HUD", "QuestTravel")
hud.questTravel = {}
local travel = hud.questTravel

local LOOKUP_TIMEOUT_MS, LOOKUP_INTERVAL_MS = 3000, 100
local NAME = "GeurtsWoodlandQuestTravel"
local PICKER_DIALOG = "GEURTS_WOODLAND_WAYSHRINE_QUESTS"
local pending, shrineSession, preferredQuestId
local isHudActive

local function Alert(message)
    ZO_Alert(UI_ALERT_CATEGORY_ERROR, SOUNDS.NEGATIVE_CLICK, message)
end

local function IsMapPoint(x, y)
    return type(x) == "number" and type(y) == "number" and x >= 0 and x <= 1 and y >= 0 and y <= 1
end

local function ReadQuestPOI(questIndex)
    local _, _, zoneIndex, poiIndex = GetJournalQuestLocationInfo(questIndex)
    if zoneIndex and zoneIndex > 0 and poiIndex and poiIndex > 0 then
        local poiX, poiY, _, _, shown = GetPOIMapInfo(zoneIndex, poiIndex)
        if shown and IsMapPoint(poiX, poiY) then return poiX, poiY end
    end
end

local function ReadObjectivePoint(questIndex)
    local breadcrumbs = WORLD_MAP_QUEST_BREADCRUMBS
    local steps = breadcrumbs:GetSteps(questIndex)
    local bestStep, bestCondition, x, y
    for stepIndex, conditions in pairs(steps or {}) do
        for conditionIndex, point in pairs(conditions) do
            if point.insideCurrentMapWorld and not point.isBreadcrumb
                and point.symbolicState ~= QUEST_PIN_STATE_IS_SYMBOLIC_POSITION and IsMapPoint(point.xLoc, point.yLoc)
                and (not bestStep or stepIndex < bestStep or (stepIndex == bestStep and conditionIndex < bestCondition)) then
                bestStep, bestCondition, x, y = stepIndex, conditionIndex, point.xLoc, point.yLoc
            end
        end
    end
    if bestStep then return x, y end

    return ReadQuestPOI(questIndex)
end

local function ReadMapBounds(mapId)
    local x, y, width, height = GetUniversallyNormalizedMapInfo(mapId)
    if width and height and width > 0 and height > 0 then return x, y, width, height end
end

local function FindNearestWayshrine(mapId, x, y)
    local left, top, width, height = ReadMapBounds(mapId)
    local worldX, worldY
    if left then worldX, worldY = left + x * width, top + y * height end
    local originalFloor = GetMapFloorInfo()
    local closest, name, distance
    local visited = {}

    -- Enclosing maps provide wayshrines for objectives inside dungeons and towns.
    for _ = 1, 4 do
        local currentMapId = GetCurrentMapId()
        if visited[currentMapId] then break end
        visited[currentMapId] = true
        left, top, width, height = ReadMapBounds(currentMapId)
        if currentMapId == mapId or (worldX and left) then
            if not worldX then
                width, height = GetMapNumTiles()
                width, height = math.max(1, width or 1), math.max(1, height or 1)
            end
            for node = 1, GetNumFastTravelNodes() do
                local known, nodeName, nodeX, nodeY, _, _, poiType, shown, locked = GetFastTravelNodeInfo(node)
                if known and nodeName and not locked and shown and poiType == POI_TYPE_WAYSHRINE
                    and IsMapPoint(nodeX, nodeY) and not GetFastTravelNodeOutboundOnlyInfo(node) then
                    local dx, dy
                    if worldX then
                        dx, dy = left + nodeX * width - worldX, top + nodeY * height - worldY
                    else
                        dx, dy = (nodeX - x) * width, (nodeY - y) * height
                    end
                    local squared = dx * dx + dy * dy
                    if not distance or squared < distance or (squared == distance and node < closest) then
                        closest, name, distance = node, nodeName, squared
                    end
                end
            end
        end
        if not worldX or GetMapType() == MAPTYPE_WORLD or MapZoomOut() ~= SET_MAP_RESULT_MAP_CHANGED then break end
    end
    -- Restore the map before any callbacks or travel dialogs can observe the temporary map reads.
    if GetCurrentMapId() ~= mapId and SetMapToMapId(mapId) == SET_MAP_RESULT_FAILED then
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        return
    end
    if originalFloor and originalFloor > 0 and GetMapFloorInfo() ~= originalFloor then SetMapFloor(originalFloor) end
    return closest, name, distance
end

local function ActiveWayshrine()
    if GetInteractionType() == INTERACTION_FAST_TRAVEL then return ZO_Map_GetFastTravelNode() end
end

local function IsWorldReady()
    return isHudActive and isHudActive() and IsPlayerActivated() and not SCENE_MANAGER.isLoadingScreenShown
end

local function CanTravel()
    return IsWorldReady() and not IsUnitDead("player") and not IsUnitInCombat("player")
        and (ActiveWayshrine() or (not IsInCampaign() and CanLeaveCurrentLocationViaTeleport()))
end

local function DialogBlockReason()
    if ZO_Dialogs_IsShowingDialog() then return "dialog-showing" end
    if ZO_Dialogs_IsDialogQueuePaused() then return "dialog-queue-paused" end
end

local function ConfirmTravel(node, name, questName, origin, session)
    trace.Event("confirm-travel", "node", node, "origin", origin or 0, "wayshrine", origin ~= nil,
        "picker", session ~= nil)
    local blocked = session and shrineSession ~= session and "picker-session-ended" or DialogBlockReason()
    if blocked then
        trace.Event("travel-confirmation-blocked", "reason", blocked, "node", node)
        return
    end
    local allowed = CanTravel()
    if not allowed or (origin and ActiveWayshrine() ~= origin) then
        trace.Event("travel-confirmation-blocked", "reason", allowed and "origin-changed" or "travel-unavailable")
        Alert("You cannot travel to a wayshrine right now.")
        return
    end
    if origin == node then
        trace.Event("travel-confirmation-blocked", "reason", "already-at-wayshrine", "node", node)
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "You are already at the closest wayshrine.")
        return
    end
    local dialogName = origin and "FAST_TRAVEL_CONFIRM" or "RECALL_CONFIRM"
    local data = {nodeIndex = node, geurtsQuestName = questName, geurtsShrineSession = session}
    local surcharge = not origin and GetRecallCooldown() or 0
    ZO_Dialogs_ShowPlatformDialog(dialogName, data, {mainTextParams = {name}})
    local dialog = ZO_Dialogs_FindDialog(dialogName)
    local displayed = dialog ~= nil and dialog.data == data
    trace.Event("travel-confirmation-requested", "dialog", dialogName, "node", node, "surcharge-ms", surcharge,
        "displayed", displayed)
    return displayed
end

local function FindWorldMapWaypointWayshrine(mapId, x, y)
    local left, top, width, height = ReadMapBounds(mapId)
    if not left then return FindNearestWayshrine(mapId, x, y) end
    local worldX, worldY = left + x * width, top + y * height
    local closest, name, distance = FindNearestWayshrine(mapId, x, y)
    -- The world map can hide local wayshrines, even when the waypoint is inside their zone.
    for index = 1, GetNumMaps() do
        local zoneMap = GetMapIdByIndex(index)
        if zoneMap and zoneMap > 0 and zoneMap ~= mapId then
            local zx, zy, zw, zh = ReadMapBounds(zoneMap)
            if zx and worldX >= zx and worldX <= zx + zw and worldY >= zy and worldY <= zy + zh
                and SetMapToMapId(zoneMap) ~= SET_MAP_RESULT_FAILED then
                local zoneX, zoneY = GetMapPlayerWaypoint()
                if IsMapPoint(zoneX, zoneY) and (zoneX ~= 0 or zoneY ~= 0) then
                    local node, nodeName, nodeDistance = FindNearestWayshrine(zoneMap, zoneX, zoneY)
                    if node and (not closest or nodeDistance < distance) then
                        closest, name, distance = node, nodeName, nodeDistance
                    end
                end
            end
        end
    end
    return closest, name
end

local function SelectMapFloor(mapId, floor)
    if GetCurrentMapId() ~= mapId then
        if SetMapToMapId(mapId) == SET_MAP_RESULT_FAILED or GetCurrentMapId() ~= mapId then return false end
    end
    if floor and floor > 0 and GetMapFloorInfo() ~= floor then
        SetMapFloor(floor)
        return GetMapFloorInfo() == floor
    end
    return true
end

local function HasLookupMap(request)
    return GetCurrentMapId() == request.mapId and GetMapFloorInfo() == request.floor
        and GetMapTileTexture(1) == request.tileKey
end

local function ClearLookup()
    local request = pending
    pending = nil
    if not request then return true end
    if request.timer then zo_removeCallLater(request.timer) end
    if not request.origin then return true end
    if request.task then CancelRequestJournalQuestConditionAssistance(request.task) end
    if not IsWorldReady() then
        trace.Event("wayshrine-map-restore-skipped", "reason", "world-transition", "map", request.mapId)
        return false
    end
    if not HasLookupMap(request) then
        trace.Event("wayshrine-map-restore-skipped", "reason", "map-changed", "map", request.mapId, "floor", request.floor or 0)
        return false
    end
    if not SelectMapFloor(request.previousMap, request.previousFloor) then
        trace.Event("wayshrine-map-restore-skipped", "reason", "map-restore-failed", "map", request.previousMap, "floor", request.previousFloor or 0)
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        return false
    end
    return true
end

local function ScheduleLookup(request, resolve, delay)
    request.timer = zo_callLater(function()
        request.timer = nil
        resolve(request)
    end, delay)
end

local function ResolveDestination(request)
    if pending ~= request then return end
    if not IsWorldReady() then
        trace.Event("recall-lookup-canceled", "reason", "world-transition")
        ClearLookup()
        return
    end
    if not HasLookupMap(request) then
        trace.Event("recall-lookup-canceled", "reason", "map-changed", "map", request.mapId, "floor", request.floor or 0)
        ClearLookup()
        return
    end
    local ping = ZO_WorldMap_GetQuestPingData()
    local mapShowing = ZO_WorldMap_IsWorldMapShowing()
    if not IsValidQuestIndex(request.index) or GetJournalQuestId(request.index) ~= request.id
        or not ping or ping.questIndex ~= request.index
        or (request.sawMap and not mapShowing) or ZO_Dialogs_IsShowingDialog() then
        ClearLookup()
        return
    end
    request.sawMap = mapShowing
    local expired = GetFrameTimeMilliseconds() >= request.deadline
    local breadcrumbs = WORLD_MAP_QUEST_BREADCRUMBS
    if not expired and (not mapShowing or breadcrumbs:DoesQuestHavePendingTasks(request.index)) then
        ScheduleLookup(request, ResolveDestination, LOOKUP_INTERVAL_MS)
        return
    end

    ClearLookup()
    if not mapShowing or not WORLD_MAP_MANAGER:IsMapChangingAllowed() then return end
    local x, y = ReadObjectivePoint(request.index)
    if not x then
        Alert("ESO has no map location for the current quest objective.")
        return
    end
    local node, name = FindNearestWayshrine(request.mapId, x, y)
    if node then
        ConfirmTravel(node, name, GetJournalQuestName(request.index), ActiveWayshrine())
    else
        Alert("No unlocked wayshrine was found near that objective.")
    end
end

local function OpenRecall(questIndex, questId)
    trace.Event("recall-lookup")
    ZO_WorldMap_ShowQuestOnMap(questIndex)
    local ping = ZO_WorldMap_GetQuestPingData()
    if not ping or ping.questIndex ~= questIndex then return end
    local request = {
        index = questIndex, id = questId, mapId = GetCurrentMapId(),
        floor = GetMapFloorInfo(), tileKey = GetMapTileTexture(1),
        deadline = GetFrameTimeMilliseconds() + LOOKUP_TIMEOUT_MS,
    }
    pending = request
    ScheduleLookup(request, ResolveDestination, LOOKUP_INTERVAL_MS)
end

local function SetMapToObjective(questIndex)
    local numSteps = GetJournalQuestNumSteps(questIndex)
    for step = QUEST_MAIN_STEP_INDEX, numSteps do
        for condition = 1, GetJournalQuestNumConditions(questIndex, step) do
            local _, _, failed, complete, _, visible = GetJournalQuestConditionValues(questIndex, step, condition)
            if visible and not failed and not complete
                and SetMapToQuestCondition(questIndex, step, condition) ~= SET_MAP_RESULT_FAILED then
                return true, step, condition
            end
        end
        if IsJournalQuestStepEnding(questIndex, step)
            and SetMapToQuestStepEnding(questIndex, step) ~= SET_MAP_RESULT_FAILED then
            return true, step, 1
        end
    end
    return SetMapToQuestZone(questIndex) ~= SET_MAP_RESULT_FAILED
end

function travel.IsLookingUpShrineQuest()
    return pending and pending.origin ~= nil
end

local function ShowPicker(session)
    if not travel.IsPickerEnabled() or shrineSession ~= session or not CanTravel()
        or ActiveWayshrine() ~= session.origin then return end
    local blocked = DialogBlockReason()
    if blocked then
        trace.Event("wayshrine-picker-blocked", "reason", blocked, "origin", session.origin)
        return
    end
    session.mode = "picker"
    return ZO_Dialogs_ShowDialog(PICKER_DIALOG, session) ~= nil
end

local function CloseShrineSession(endInteraction)
    local session = shrineSession
    shrineSession = nil
    local restored = ClearLookup()
    if not session then return restored end
    ZO_Dialogs_ReleaseDialog(PICKER_DIALOG)
    if endInteraction and IsWorldReady() and ActiveWayshrine() == session.origin then
        EndInteraction(INTERACTION_FAST_TRAVEL)
    end
    return restored
end

local function ReleasePickerForAction(session, action)
    if not session or shrineSession ~= session then return false end
    if not ZO_Dialogs_ReleaseDialogOnButtonPress(PICKER_DIALOG) then return false end
    -- ESO may show a queued dialog or run another callback while releasing the picker.
    if shrineSession ~= session then return false end
    local blocked = not IsWorldReady() and "world-transition"
        or ActiveWayshrine() ~= session.origin and "origin-changed"
        or DialogBlockReason()
    if blocked then
        trace.Event("wayshrine-picker-action-blocked", "action", action, "reason", blocked, "origin", session.origin)
        CloseShrineSession(true)
        return false
    end
    session.mode = action
    return true
end

function travel.OpenWaypoint(point)
    if ZO_Dialogs_IsShowingDialog() then return end
    if not CanTravel() or not WORLD_MAP_MANAGER:IsMapChangingAllowed() then
        Alert("You cannot travel to a wayshrine right now.")
        return
    end
    if pending or shrineSession then
        trace.Event("waypoint-lookup-replaced-quest", "pending-lookup", pending ~= nil, "picker-session", shrineSession ~= nil)
        if not CloseShrineSession(false) then return end
    end
    local previousMap, previousFloor = GetCurrentMapId(), GetMapFloorInfo()
    local selected = not point or (SelectMapFloor(point.mapId, point.floor)
        and (not point.tileKey or GetMapTileTexture(1) == point.tileKey))
    local mapId, x, y
    if selected then
        -- A waypoint set before a UI reload may only be visible on an enclosing map.
        for _ = 1, 4 do
            local waypointX, waypointY = GetMapPlayerWaypoint()
            if IsMapPoint(waypointX, waypointY) and (waypointX ~= 0 or waypointY ~= 0) then
                mapId, x, y = GetCurrentMapId(), waypointX, waypointY
                break
            end
            if GetMapType() == MAPTYPE_WORLD or MapZoomOut() ~= SET_MAP_RESULT_MAP_CHANGED then break end
        end
    end
    local node, name, lookupFloor
    if mapId then
        lookupFloor = GetMapFloorInfo()
        if GetMapType() == MAPTYPE_WORLD then
            node, name = FindWorldMapWaypointWayshrine(mapId, x, y)
        else
            node, name = FindNearestWayshrine(mapId, x, y)
        end
    end
    if not SelectMapFloor(previousMap, previousFloor) then
        trace.Event("waypoint-lookup-blocked", "reason", "map-restore-failed", "map", previousMap, "floor", previousFloor or 0)
        CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
        return
    end
    if not selected then
        trace.Event("waypoint-lookup-blocked", "reason", "waypoint-map-unavailable", "map", point.mapId, "floor", point.floor or 0)
        Alert("ESO could not open the waypoint's map or floor.")
        return
    end
    trace.Event("waypoint-lookup", "map", mapId or 0, "floor", lookupFloor or 0, "node", node or 0)
    if node then
        ConfirmTravel(node, name, nil, ActiveWayshrine())
    elseif mapId then
        Alert("No unlocked wayshrine was found near that waypoint.")
    else
        Alert("Set a map waypoint first.")
    end
end

local function ReturnToPicker(session)
    if session and not ShowPicker(session) and shrineSession == session then CloseShrineSession(true) end
end

local function FinishShrineLookup(request, x, y)
    if pending ~= request then return end
    if not IsWorldReady() then
        trace.Event("wayshrine-lookup-canceled", "reason", "world-transition")
        CloseShrineSession(false)
        return
    end
    if not HasLookupMap(request) then
        trace.Event("wayshrine-lookup-canceled", "reason", "map-changed", "map", request.mapId, "floor", request.floor or 0)
        CloseShrineSession(false)
        return
    end
    trace.Event("wayshrine-lookup-finished", "has-location", x ~= nil and y ~= nil)
    local validQuest = IsValidQuestIndex(request.index) and GetJournalQuestId(request.index) == request.id
    local canResolve = validQuest and ActiveWayshrine() == request.origin and CanTravel()
        and not ZO_Dialogs_IsShowingDialog()
    local node, name
    if canResolve then
        if not x then x, y = ReadQuestPOI(request.index) end
        if x then node, name = FindNearestWayshrine(request.mapId, x, y) end
    end
    if not ClearLookup() then
        CloseShrineSession(false)
        return
    end
    if canResolve then
        if node then
            if ConfirmTravel(node, name, GetJournalQuestName(request.index), request.origin, request.session) then
                if request.session then request.session.mode = "confirm" end
                return
            end
        elseif x then
            Alert("No unlocked wayshrine was found near that objective.")
        else
            Alert("ESO has no map location for the current quest objective.")
        end
    end
    ReturnToPicker(request.session)
end

local function OpenFromWayshrine(questIndex, questId, origin, session)
    local previousMap, previousFloor = GetCurrentMapId(), GetMapFloorInfo()
    local found, step, condition = SetMapToObjective(questIndex)
    local request = {
        origin = origin, session = session, index = questIndex, id = questId, mapId = GetCurrentMapId(),
        floor = GetMapFloorInfo(), tileKey = GetMapTileTexture(1),
        previousMap = previousMap, previousFloor = previousFloor,
    }
    pending = request
    if not found then
        ClearLookup()
        Alert("ESO has no map location for the current quest objective.")
        ReturnToPicker(session)
        return
    end
    request.task = step and RequestJournalQuestConditionAssistance(questIndex, step, condition)
    if not request.task then
        FinishShrineLookup(request)
    else
        ScheduleLookup(request, FinishShrineLookup, LOOKUP_TIMEOUT_MS)
    end
end

local function IsAimingAtWayshrine()
    local action, target, blocked = GetGameCameraInteractableActionInfo()
    if not action or not target or blocked or not DoesCurrentMapMatchMapForPlayerLocation() then return false end
    for node = 1, GetNumFastTravelNodes() do
        local _, name, _, _, _, _, poiType, shown = GetFastTravelNodeInfo(node)
        if shown and poiType == POI_TYPE_WAYSHRINE and name == target then return true end
    end
    return false
end

function travel.Open(questIndex, questId, session)
    trace.Event("travel-request", "picker", session ~= nil)
    if not IsWorldReady() then
        trace.Event("travel-request-blocked", "reason", "world-transition")
        return
    end
    if ZO_Dialogs_IsShowingDialog()
        or (session and (shrineSession ~= session or ActiveWayshrine() ~= session.origin)) then return end
    if not IsValidQuestIndex(questIndex) or GetJournalQuestId(questIndex) ~= questId then
        ReturnToPicker(session)
        return
    end
    if not CanTravel() or not WORLD_MAP_MANAGER:IsMapChangingAllowed() then
        Alert("You cannot travel to a wayshrine right now.")
        ReturnToPicker(session)
        return
    end
    ClearLookup()
    local origin = ActiveWayshrine()
    if session and (shrineSession ~= session or origin ~= session.origin) then return end
    if origin then
        OpenFromWayshrine(questIndex, questId, origin, session)
    elseif IsAimingAtWayshrine() then
        preferredQuestId = questId
        ZO_Alert(UI_ALERT_CATEGORY_ALERT, nil, "Interact with this wayshrine to travel to the quest for free.")
    else
        OpenRecall(questIndex, questId)
    end
end

local function ListQuests()
    local quests = {}
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local id = GetJournalQuestId(index)
            quests[#quests + 1] = {
                index = index, id = id, name = GetJournalQuestName(index),
                preferred = id == preferredQuestId,
                focused = GetTrackingLevel(TRACK_TYPE_QUEST, index, 0) == TRACKING_LEVEL_ASSISTED,
            }
        end
    end
    table.sort(quests, function(a, b)
        if a.preferred ~= b.preferred then return a.preferred end
        if a.focused ~= b.focused then return a.focused end
        if a.name ~= b.name then return a.name < b.name end
        return a.index < b.index
    end)
    return quests
end

local function RegisterPicker(style)
    trace.Event("register-picker")
    local width, inset, rowHeight, visibleRows = 572, 18, 46, 7
    local listTop, rowGap, scrollWidth, travelWidth = 130, 4, 16, 128
    local rowWidth = width - 2 * inset - scrollWidth
    local window = WINDOW_MANAGER:CreateControlFromVirtual(NAME .. "Picker", GuiRoot, "ZO_CustomDialogFrame")
    window:SetResizeToFitDescendents(false)
    window:GetNamedChild("BG"):SetHidden(true)
    local background = style.Backdrop(window, width, 1, 0, 0, style.colors.panel, style.colors.border)
    background:ClearAnchors()
    background:SetAnchorFill(window)
    style.RoundPanel(background)
    local title = style.Label(window, width - 2 * inset, 30, inset, 10, 19, style.colors.gold, TEXT_ALIGN_CENTER, true, true)
    title:SetText("Travel to Quest")
    title:SetDrawLayer(DL_TEXT)
    local shrine = style.Label(window, width - 2 * inset, 24, inset, 41, 14, style.colors.text, TEXT_ALIGN_CENTER, false, true)
    shrine:SetDrawLayer(DL_TEXT)
    local _, mapLabel = style.Button(window, width - 2 * inset, 42, inset, 72, function()
        local session = window.data
        if ReleasePickerForAction(session, "map") then
            if SetMapToPlayerLocation() == SET_MAP_RESULT_MAP_CHANGED then
                CALLBACK_MANAGER:FireCallbacks("OnWorldMapChanged")
            end
            ZO_WorldMap_ShowWorldMap()
        end
    end, {rounded = true, stretch = true, border = style.colors.green})
    mapLabel:SetText("Open Map")
    style.SetLabelSize(mapLabel, 18)

    local empty = style.Label(window, rowWidth, rowHeight, inset, listTop, 14, style.colors.muted, TEXT_ALIGN_CENTER, false, true)
    empty:SetText("No active quests")
    empty:SetDrawLayer(DL_TEXT)

    local rows, quests, offset, syncing = {}, {}, 0, false
    local slider = style.Control(window, CT_SLIDER, 12, 1, inset + rowWidth + 4, listTop)
    slider:SetOrientation(ORIENTATION_VERTICAL)
    slider:SetValueStep(1)
    slider:SetThumbFlushWithExtents(true)
    slider:SetMouseEnabled(true)
    local thumb = "EsoUI/Art/Miscellaneous/scrollbox_elevator.dds"
    slider:SetThumbTexture(thumb, thumb, thumb, 10, 15, 0, 0, 1, 1)
    style.Color(slider:GetThumbTextureControl(), style.colors.green)

    local close, closeLabel = style.Button(window, 130, 28, 0, 0,
        function() CloseShrineSession(true) end, {rounded = true, stretch = true})
    closeLabel:SetText(GetString(SI_DIALOG_CANCEL))
    local function Render()
        for index, row in ipairs(rows) do
            local quest = quests[offset + index]
            row.quest = quest
            row.control:SetHidden(quest == nil)
            if quest then
                row.title:SetText(quest.name)
                style.Color(row.title, (quest.focused or quest.preferred) and style.colors.gold or style.colors.text)
            end
        end
    end
    local function ScrollTo(index)
        local nextOffset = math.max(0, math.min(#quests - visibleRows, math.floor(index + 0.5)))
        if nextOffset == offset then return end
        offset = nextOffset
        syncing = true
        slider:SetValue(offset)
        syncing = false
        Render()
    end
    local function OnWheel(_, delta) ScrollTo(offset - delta) end
    window:SetHandler("OnMouseWheel", OnWheel)
    slider:SetHandler("OnMouseWheel", OnWheel)
    slider:SetHandler("OnValueChanged", function(_, value) if not syncing then ScrollTo(value) end end)
    for index = 1, visibleRows do
        local control = style.Control(window, CT_CONTROL, rowWidth, rowHeight, inset, listTop + (index - 1) * (rowHeight + rowGap))
        control:SetMouseEnabled(true)
        control:SetHandler("OnMouseWheel", OnWheel)
        local backing = style.Backdrop(control, rowWidth, rowHeight, 0, 0, style.colors.counterBackground, style.colors.border)
        style.RoundPanel(backing, 5, false)
        local label = style.Label(control, rowWidth - travelWidth - 24, rowHeight, 10, 0, 14, style.colors.text, nil, true, true)
        label:SetDrawLayer(DL_TEXT)
        label:SetMaxLineCount(2)
        local row = {control = control, title = label}
        rows[index] = row
        local button, text = style.Button(control, travelWidth, 34, rowWidth - travelWidth - 6, 6, function()
            local quest, session = row.quest, window.data
            if travel.IsPickerEnabled() and quest and ReleasePickerForAction(session, "lookup") then
                travel.Open(quest.index, quest.id, session)
            end
        end, {rounded = true, stretch = true})
        button:SetHandler("OnMouseWheel", OnWheel)
        text:SetText("Travel to Quest")
    end

    ZO_Dialogs_RegisterCustomDialog(PICKER_DIALOG, {
        customControl = window,
        setup = function(control, session)
            local _, name = GetFastTravelNodeInfo(session.origin)
            shrine:SetText(name or "")
            quests, offset = ListQuests(), 0
            preferredQuestId = nil
            local rowsShown = math.max(1, math.min(visibleRows, #quests))
            local listHeight = rowsShown * (rowHeight + rowGap) - rowGap
            empty:SetHidden(#quests > 0)
            syncing = true
            slider:SetHidden(#quests <= visibleRows)
            slider:SetHeight(listHeight)
            slider:SetMinMax(0, math.max(1, #quests - visibleRows))
            slider:SetValue(0)
            syncing = false
            local footerY = listTop + listHeight + 12
            style.Anchor(close, TOPLEFT, control, width - inset - 130, footerY)
            control:SetDimensions(width, footerY + 28 + inset)
            Render()
        end,
        noChoiceCallback = function()
            if shrineSession and shrineSession.mode == "picker" then CloseShrineSession(true) end
        end,
    })
end

function travel.Initialize(style, pickerEnabled, hudActive)
    isHudActive = hudActive
    travel.IsPickerEnabled = pickerEnabled
    RegisterPicker(style)
    ZO_PreHook("ZO_WorldMap_ShowWorldMap", function()
        if not pickerEnabled() or IsInGamepadPreferredMode() or shrineSession or not CanTravel()
            or ZO_WorldMap_IsWorldMapShowing() then return end
        local origin = ActiveWayshrine()
        if not origin then return end
        local session = {origin = origin}
        shrineSession = session
        if ShowPicker(session) then return true end
        shrineSession = nil
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_POSITION_REQUEST_COMPLETE,
        function(_, task, _, x, y, _, insideMap, breadcrumb, _, _, symbolic)
            local request = pending
            if not request or request.task ~= task then return end
            request.task = nil
            if insideMap and not breadcrumb and symbolic ~= QUEST_PIN_STATE_IS_SYMBOLIC_POSITION and IsMapPoint(x, y) then
                FinishShrineLookup(request, x, y)
            else
                FinishShrineLookup(request)
            end
        end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_END_FAST_TRAVEL_INTERACTION, function() CloseShrineSession(false) end)
    SecurePostHook(ESO_Dialogs.FAST_TRAVEL_CONFIRM, "finishedCallback", function(dialog)
        local data = dialog.data
        local session = data and data.geurtsShrineSession
        if not session then return end
        trace.Event("wayshrine-confirmation-finished", "node", data.nodeIndex,
            "confirmed", data.confirmedFastTravel == true, "session-current", shrineSession == session)
        if shrineSession ~= session then return end
        if data.confirmedFastTravel then
            shrineSession = nil
        else
            zo_callLater(function() ReturnToPicker(session) end, 0)
        end
    end)
end

function travel.Suspend(event)
    trace.Event("transition-suspend", "trigger", event or "activation-reset",
        "had-lookup", pending ~= nil, "had-picker", shrineSession ~= nil)
    preferredQuestId = nil
    CloseShrineSession(false)
end
