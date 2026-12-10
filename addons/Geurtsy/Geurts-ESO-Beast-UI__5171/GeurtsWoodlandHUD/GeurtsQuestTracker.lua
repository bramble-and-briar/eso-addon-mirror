local hud = GeurtsESOBeast.hud
local trace = GeurtsESOBeast.log.For("HUD", "QuestTracker")
hud.questTracker = {}
local tracker = hud.questTracker
local NAME = "GeurtsWoodlandHUDQuestTracker"
local ABANDON_DIALOG = NAME .. "Abandon"
local DEFAULT_WIDTH, MIN_WIDTH, INSET = 340, 280, 20
local CORNER_RADIUS, CORNER_INSET = 12, 9
local DEFAULT_PAGE_SIZE, ROW_BUTTON_GAP, ROW_BUTTON_HEIGHT = 3, 8, 21
local TITLE_HEIGHT, LOCATION_HEIGHT, OBJECTIVE_LINE_HEIGHT = 19, 14, 14
local FOOTER_BUTTON_HEIGHT, FOOTER_GAP, NAV_HEIGHT = 23, 4, 22
local ROW_ACTIONS = {
    {control = "track", setting = "showQuestTrackButton"},
    {control = "pins", setting = "showQuestPinsButton"},
    {control = "detailsButton", setting = "showQuestDetailsButton"},
    {control = "abandon", setting = "showQuestAbandonButton"},
}
local EMPTY_MESSAGE = {
    focused = "No quest is tracked.",
    tracked = "No quests are tracked.",
    ending = "No quests are ready to turn in.",
    all = "No quests in the journal.",
}
local VIEW_BUTTON_LABEL = { focused = "Show Focused Quest", tracked = "Show Tracked Quests", ending = "Show Turn-Ins" }
local EMPTY_HEIGHT = 21
local RESIZE_UPDATE = NAME .. "Resize"
local HIDE, SHOW = -1, 1
local untintedMarkerColor = {r = 1, g = 1, b = 1}

local getCalamathTooltip
if CQuestTracker and CQuestTracker.SetSharedEnvironment and getfenv and setfenv then
    -- Calamath's shared environment is available to Lua chunks during loading.
    local addonEnvironment = getfenv(1)
    CQuestTracker:SetSharedEnvironment()
    getCalamathTooltip = GetQuestTooltipManager
    setfenv(1, addonEnvironment)
end

local function FindQuest(id)
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) and GetJournalQuestId(index) == id then return index end
    end
end

local function ReadLocation(index)
    local zone, objective, zoneIndex, poiIndex = GetJournalQuestLocationInfo(index)
    if (not zone or zone == "") and zoneIndex and zoneIndex > 0 then
        zone = GetZoneNameByIndex(zoneIndex)
    end
    if (not objective or objective == "") and zoneIndex and zoneIndex > 0 and poiIndex and poiIndex > 0 then
        objective = GetPOIInfo(zoneIndex, poiIndex)
    end
    zone = zo_strformat("<<C:1>>", zone or "")
    objective = zo_strformat("<<C:1>>", objective or "")
    if objective == "" or objective == zone then return zone end
    if zone == "" then return objective end
    return objective .. " · " .. zone
end

local function ReadJournal()
    local quests = {}
    for index = 1, MAX_JOURNAL_QUESTS do
        if IsValidQuestIndex(index) then
            local id = GetJournalQuestId(index)
            local name, _, step, stepType, override, complete, tracked = GetJournalQuestInfo(index)
            if id and id > 0 and name and name ~= "" then
                local ending = complete or stepType == QUEST_STEP_TYPE_END
                    or IsJournalQuestStepEnding(index, QUEST_MAIN_STEP_INDEX)
                quests[#quests + 1] = {
                    id = id, index = index, name = name, step = step, override = override,
                    ending = not not ending, tracked = not not tracked,
                    focused = not not GetTrackedIsAssisted(TRACK_TYPE_QUEST, index),
                }
            end
        end
    end
    table.sort(quests, function(left, right)
        if left.focused ~= right.focused then return left.focused end
        if left.tracked ~= right.tracked then return left.tracked end
        return left.index < right.index
    end)
    return quests
end

local function ReadObjective(quest, showProgress)
    if quest.ending then
        local goal, _, _, _, _, journalStep = GetJournalQuestEnding(quest.index)
        if journalStep and journalStep ~= "" then return journalStep end
        if goal and goal ~= "" then return goal end
    end
    if quest.override and quest.override ~= "" then return quest.override end
    for condition = 1, GetJournalQuestNumConditions(quest.index, QUEST_MAIN_STEP_INDEX) do
        local text, current, maximum, failed, finished, _, visible =
            GetJournalQuestConditionInfo(quest.index, QUEST_MAIN_STEP_INDEX, condition, true)
        if text and text ~= "" and visible and not failed and not finished then
            if showProgress and maximum and maximum > 1 then return string.format("%s (%d/%d)", text, current, maximum) end
            return text
        end
    end
    return quest.step or ""
end

local function KeepOnCompass(quest)
    return quest.focused or quest.tracked
end

local function HideByDefault(quest, global)
    return global and not quest.ending and not KeepOnCompass(quest)
end

function tracker:ShouldHide(quest, global)
    if KeepOnCompass(quest) then return false end
    local choice = self.overrides[tostring(quest.id)]
    if choice then return choice == HIDE end
    return HideByDefault(quest, global)
end

function tracker:ToggleQuestPins(quest)
    trace.Event("toggle-pins")
    local index = FindQuest(quest.id)
    if not index then return end
    local level = GetTrackingLevel(TRACK_TYPE_QUEST, index)
    if level == TRACKING_LEVEL_TRACKED or level == TRACKING_LEVEL_ASSISTED then return end
    local global = self.settings.hideUnfinishedQuests
    local hide = not self:ShouldHide(quest, global)
    self.overrides[tostring(quest.id)] = hide and HIDE or (HideByDefault(quest, global) and SHOW or nil)
    self:Refresh()
end

function tracker:SyncAcceptedPins(quests, enabled, global, rebuildVisible)
    local applied, restored = {}, false
    for _, quest in ipairs(quests) do
        local previouslyHidden = self.hiddenQuests[quest.id]
        if enabled and self:ShouldHide(quest, global) then
            if previouslyHidden ~= quest.index or self.rebuiltAll or self.rebuiltQuest[quest.index] then
                -- The native compass uses these pins. World map breadcrumbs have their own controls.
                RemoveMapQuestPins(quest.index)
                COMPASS:RemoveAreaPinsByQuest(quest.index)
            end
            applied[quest.id] = quest.index
        elseif previouslyHidden or rebuildVisible then
            RemoveMapQuestPins(quest.index)
            AddMapQuestPins(quest.index, GetTrackingLevel(TRACK_TYPE_QUEST, quest.index))
            restored = true
        end
    end
    self.hiddenQuests = applied
    self.rebuiltAll, self.rebuiltQuest = false, {}
    if restored then
        local refreshing = COMPASS.refreshingJournalIndex
        COMPASS.refreshingJournalIndex = true
        COMPASS:PerformFullAreaQuestUpdate()
        COMPASS.refreshingJournalIndex = refreshing
    end
end

function tracker:SyncCompassQuestMode(manage)
    local mode = tonumber(GetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS))
    local preferred = self.settings.originalCompassQuestMode
    if manage and mode ~= COMPASS_ACTIVE_QUESTS_CHOICE_ON then
        if preferred == nil then self.settings.originalCompassQuestMode = mode end
        SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS, tostring(COMPASS_ACTIVE_QUESTS_CHOICE_ON))
        return true
    elseif not manage and preferred ~= nil then
        self.settings.originalCompassQuestMode = nil
        if mode == COMPASS_ACTIVE_QUESTS_CHOICE_ON then
            SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS, tostring(preferred))
            return true
        end
    end
    return false
end

function tracker:SyncCompassOffers(hide)
    local settings = self.settings
    local shown = GetSetting_Bool(SETTING_TYPE_UI, UI_SETTING_COMPASS_QUEST_GIVERS)
    if hide then
        if shown then
            settings.questOfferCompassChanged = true
            SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_QUEST_GIVERS, tostring(false))
        end
    elseif settings.questOfferCompassChanged then
        settings.questOfferCompassChanged = nil
        if not shown then SetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_QUEST_GIVERS, tostring(true)) end
    end
end

function tracker.UsesFixedQuestReticles()
    local markers = GeurtsESOBeast.minimap and GeurtsESOBeast.minimap.questMarkers or GeurtsESOBeastQuestMarkers
    return markers and markers.usesFixedReticles
end

function tracker:GetQuestMarkerColor(quest, pinType)
    if self.UsesFixedQuestReticles() then return untintedMarkerColor end
    local settings = self.settings
    if quest.focused or quest.tracked then return settings.trackedQuestMarkerColor end
    if quest.ending or self.endingTypes[pinType] then return settings.untrackedQuestMarkerColor end
    return settings.unfinishedQuestMarkerColor
end

function tracker:SyncCompassMarkerColors(quests)
    if not SetPinTint or not GetJournalQuestConditionType or not self.markerQuests then return end
    for _, quest in ipairs(quests) do
        if not self.hiddenQuests[quest.id] then
            local trackingLevel = GetTrackingLevel(TRACK_TYPE_QUEST, quest.index)
            for step = QUEST_MAIN_STEP_INDEX, GetJournalQuestNumSteps(quest.index) do
                for condition = 1, GetJournalQuestNumConditions(quest.index, step) do
                    local pinType = GetJournalQuestConditionType(quest.index, step, condition, trackingLevel)
                    if ZO_MapPin.QUEST_PIN_TYPES[pinType] then
                        local color = self:GetQuestMarkerColor(quest, pinType)
                        -- The compass identifies quest conditions by zero-based indices.
                        SetPinTint(pinType, color.r, color.g, color.b, quest.index - 1, step - 1, condition - 1)
                    end
                end
            end
        end
    end
end

function tracker:SyncWorldMapMarkerColor(pin, pinType)
    if not self.hasCharacter then return end
    local texture = pin.backgroundControl
    if not texture then return end
    local original = self.mapMarkerColors[pin]
    local quest = self.markerQuests and ZO_MapPin.QUEST_PIN_TYPES[pinType] and self.markerQuests[pin:GetQuestIndex()]
    if quest then
        if not original then
            original = {texture:GetColor()}
            self.mapMarkerColors[pin] = original
        end
        local color = self:GetQuestMarkerColor(quest, pinType)
        texture:SetColor(color.r, color.g, color.b, original[4])
    elseif original then
        texture:SetColor(unpack(original))
        self.mapMarkerColors[pin] = nil
    end
end

function tracker:SyncWorldMapPinVisibility(pin, pinType, tag)
    local previous = self.hiddenMapPins[pin]
    if not self.filterWorldMap and not previous then return end
    local accepted = ZO_MapPin.QUEST_PIN_TYPES[pinType]
    local samePin = previous and previous.tag == tag and (previous.pinType == pinType
        or (accepted and ZO_MapPin.QUEST_PIN_TYPES[previous.pinType]))
    local hide = self.filterWorldMap and self.offerTypes[pinType]
    if self.filterWorldMap and not hide and accepted and not self.endingTypes[pinType] then
        local index = pin:GetQuestIndex()
        local hiddenQuestId = self.mapHiddenQuests[index]
        if hiddenQuestId and GetJournalQuestId(index) == hiddenQuestId then
            local level = GetTrackingLevel(TRACK_TYPE_QUEST, index)
            hide = level ~= TRACKING_LEVEL_TRACKED and level ~= TRACKING_LEVEL_ASSISTED
        end
    end

    if not hide and not samePin then
        self.hiddenMapPins[pin] = nil
        return
    end
    local restore = not hide and pin:IsLocationValid()
    -- Map search areas are separate pooled controls, so hide them along with the icon.
    local controls = {icon = pin:GetControl(), area = pin.pinBlob, polygon = pin.polygonBlob}
    local hidden = {}
    for part, control in pairs(controls) do
        local wasHiddenByUs = samePin and previous.controls[part] == control
        if hide and not control:IsHidden() then
            control:SetHidden(true)
            hidden[part] = control
        elseif wasHiddenByUs and restore then
            if control:IsHidden() then control:SetHidden(false) end
        elseif wasHiddenByUs then
            hidden[part] = control
        end
    end
    self.hiddenMapPins[pin] = next(hidden) and {pinType = pinType, tag = tag, controls = hidden} or nil
end

function tracker:SyncWorldMap()
    if not self.hasCharacter then return end
    if not self.filterWorldMap and not self.markerQuests and not next(self.hiddenMapPins)
        and not next(self.mapMarkerColors) then return end
    local manager = ZO_WorldMap_GetPinManager and ZO_WorldMap_GetPinManager()
    if not manager then return end
    local applied = {}
    for _, pin in pairs(manager:GetActiveObjects()) do
        local pinType, tag = pin:GetPinTypeAndTag()
        self:SyncWorldMapMarkerColor(pin, pinType)
        self:SyncWorldMapPinVisibility(pin, pinType, tag)
        applied[pin] = self.hiddenMapPins[pin]
    end
    self.hiddenMapPins = applied
end

function tracker:ToggleTrack(quest)
    trace.Event("toggle-tracking")
    local index = FindQuest(quest.id)
    if not index then return end
    if GetIsTracked(TRACK_TYPE_QUEST, index) then
        FOCUSED_QUEST_TRACKER:StopTracking(TRACK_TYPE_QUEST, index)
    else
        FOCUSED_QUEST_TRACKER:ForceAssist(index)
    end
    self:Refresh()
end

function tracker:ConfirmAbandon(quest)
    trace.Event("abandon-quest-prompt")
    local index = FindQuest(quest.id)
    if index and CanAbandonJournalQuest(index) then
        ZO_Dialogs_ShowPlatformDialog(ABANDON_DIALOG, {id = quest.id, name = quest.name, character = self.character})
    end
end

function tracker:Anchor(position)
    local panel = self.panel
    position = position or self.settings.questTrackerPosition
    panel:ClearAnchors()
    if self.dock then
        panel:SetAnchor(TOPRIGHT, self.dock, BOTTOMRIGHT, 0, self.dockGap or hud.panelLayout:PanelGap())
    elseif position then
        panel:SetAnchor(TOPLEFT, self.parent, TOPLEFT, position.x, position.y)
    else
        panel:SetAnchor(BOTTOMRIGHT, self.parent, BOTTOMRIGHT, -16, -42)
    end
end

function tracker:SetPosition(position)
    local drag = self.resizeDrag
    if drag then
        drag.position = position
    else
        self.settings.questTrackerPosition = position
    end
    self:Anchor(position)
end

local function BindTooltip(control, text)
    control:SetHandler("OnMouseEnter", function(button) ZO_Tooltips_ShowTextTooltip(button, TOP, text) end)
    control:SetHandler("OnMouseExit", function(button)
        if InformationTooltip and InformationTooltip:GetOwner() == button then ZO_Tooltips_HideTextTooltip() end
    end)
end

function tracker:UpdateResize()
    local drag = self.resizeDrag
    local mouseX, mouseY = GetUIMousePosition()
    local width = math.max(MIN_WIDTH, math.min(drag.maxWidth,
        drag.startWidth + drag.horizontal * (mouseX - drag.mouseX) / drag.scaleX))
    local height = math.max(self.minimumHeight, math.min(drag.maxHeight,
        drag.startHeight + drag.vertical * (mouseY - drag.mouseY) / drag.scaleY))
    if width == drag.width and height == drag.height then return end
    drag.width, drag.height = width, height
    local left = drag.horizontal < 0 and drag.right - width * drag.scaleX or drag.left
    local top = drag.vertical < 0 and drag.bottom - height * drag.scaleY or drag.top
    -- Resize from screen pixels and anchor in the parent's UI coordinates.
    drag.position = {x = left / drag.parentScaleX, y = top / drag.parentScaleY}
    self:Render(self.quests, true, self.filterWorldMap)
    self:Anchor(drag.position)
    if self.layoutTarget then
        hud.panelLayout:Arrange(self.layoutTarget)
        drag.position = {x = self.panel:GetLeft() - self.parent:GetLeft(), y = self.panel:GetTop() - self.parent:GetTop()}
    end
end

function tracker:FinishResize(save)
    local drag = self.resizeDrag
    if not drag then return end
    if save then self:UpdateResize() end
    self.resizeDrag = nil
    EVENT_MANAGER:UnregisterForUpdate(RESIZE_UPDATE)
    if save and (drag.width ~= drag.startWidth or drag.height ~= drag.startHeight) then
        self.settings.questTrackerDimensions = {width = drag.width, height = drag.height}
        self.settings.questTrackerPosition = drag.position
    else
        self.page, self.pageSize = drag.startPage, drag.startPageSize
        self.pageQuestId = drag.startQuestId
    end
    self:Anchor()
    if save then
        self:Render(self.quests, true, self.filterWorldMap)
    else
        WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE)
    end
end

function tracker:StartResize(horizontal, vertical)
    trace.Event("resize-started", horizontal, vertical)
    if hud.panelLayout:IsLocked() or self.resizeDrag then return end
    local left, top, right, bottom = self.panel:GetScreenRect()
    local parentLeft, parentTop, parentRight, parentBottom = self.parent:GetScreenRect()
    local parentWidth, parentHeight = self.parent:GetWidth(), self.parent:GetHeight()
    if parentWidth <= 0 or parentHeight <= 0 then return end

    local parentScaleX = (parentRight - parentLeft) / parentWidth
    local parentScaleY = (parentBottom - parentTop) / parentHeight
    local scaleX = (right - left) / self.layoutWidth
    local scaleY = (bottom - top) / self.layoutHeight
    if parentScaleX <= 0 or parentScaleY <= 0 or scaleX <= 0 or scaleY <= 0 then return end

    local mouseX, mouseY = GetUIMousePosition()
    self.resizeDrag = {
        mouseX = mouseX, mouseY = mouseY, horizontal = horizontal, vertical = vertical,
        left = left - parentLeft, top = top - parentTop,
        right = right - parentLeft, bottom = bottom - parentTop,
        scaleX = scaleX, scaleY = scaleY,
        parentScaleX = parentScaleX, parentScaleY = parentScaleY,
        maxWidth = (horizontal < 0 and right - parentLeft or parentRight - left) / scaleX,
        maxHeight = (vertical < 0 and bottom - parentTop or parentBottom - top) / scaleY,
        startWidth = self.layoutWidth, startHeight = self.layoutHeight,
        startPage = self.page, startPageSize = self.pageSize, startQuestId = self.pageQuestId,
        width = self.layoutWidth, height = self.layoutHeight,
    }
    self:HideQuestTooltip()
    EVENT_MANAGER:RegisterForUpdate(RESIZE_UPDATE, 16, function() self:UpdateResize() end)
end

function tracker:CreateResizeGrip(point, horizontal, vertical)
    local style = self.style
    local grip = style.Control(self.panel, CT_CONTROL, INSET, INSET, 0, 0)
    style.Anchor(grip, point, self.panel, 0, 0)
    grip:SetMouseEnabled(true)
    grip:SetHidden(true)
    local cursor = horizontal == vertical and MOUSE_CURSOR_RESIZE_NWSE or MOUSE_CURSOR_RESIZE_NESW
    grip:SetHandler("OnMouseEnter", function() WINDOW_MANAGER:SetMouseCursor(cursor) end)
    grip:SetHandler("OnMouseExit", function() WINDOW_MANAGER:SetMouseCursor(MOUSE_CURSOR_DO_NOT_CARE) end)
    grip:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then self:StartResize(horizontal, vertical) end
    end)
    return grip
end

local function QuestTooltipAnchor(panel)
    local x, y = panel:GetCenter()
    local centerX, centerY = GuiRoot:GetCenter()
    local alignBottom = y >= centerY
    if x >= centerX then
        return alignBottom and BOTTOMRIGHT or TOPRIGHT, -10, alignBottom and BOTTOMLEFT or TOPLEFT
    end
    return alignBottom and BOTTOMLEFT or TOPLEFT, 10, alignBottom and BOTTOMRIGHT or TOPRIGHT
end

local function ShowJournalTooltip(tooltip, index, ending, showProgress)
    local name, background, step, _, override, _, _, _, _, questType = GetJournalQuestInfo(index)
    local location = ReadLocation(index)
    local questTypeName = GetString("SI_QUESTTYPE", questType)
    if questTypeName == "" then questTypeName = "Quest" end
    tooltip:AddLine(name, "ZoFontWinH3")
    tooltip:AddLine(location ~= "" and questTypeName .. " · " .. location or questTypeName, "ZoFontGameSmall")
    if background and background ~= "" then
        tooltip:AddVerticalPadding(6)
        tooltip:AddLine("Background", "ZoFontWinH5")
        tooltip:AddLine(background, "ZoFontGameMedium")
    end

    if step == "" then step = nil end
    local action = ReadObjective({index = index, ending = ending, step = step, override = override}, showProgress)
    if step or action ~= "" then
        tooltip:AddVerticalPadding(6)
        tooltip:AddLine("Objective", "ZoFontWinH5")
        if step then tooltip:AddLine(step, "ZoFontGameMedium") end
        if action ~= "" and action ~= step then tooltip:AddLine(action, "ZoFontGameMedium") end
    end
end

function tracker:HideQuestTooltip()
    local tooltip = self.questTooltip
    if tooltip and tooltip:GetOwner() == self.panel then
        if tooltip == InformationTooltip then
            ClearTooltip(tooltip)
        else
            tooltip:HideQuestTooltip()
        end
    end
    self.questTooltip, self.tooltipRow = nil, nil
end

function tracker:ShowQuestTooltipAt(index, owner, point, offsetX, offsetY, relativePoint, ending, showProgress, allowJournalFallback)
    local tooltip = getCalamathTooltip and getCalamathTooltip()
    if tooltip and tooltip.ShowQuestTooltip and tooltip.GetOwner and tooltip.HideQuestTooltip then
        tooltip:ShowQuestTooltip(index, owner, point, offsetX, offsetY, relativePoint)
        return tooltip
    end
    if allowJournalFallback == false then return end
    tooltip = InformationTooltip
    if tooltip then
        InitializeTooltip(tooltip, owner, point, offsetX, offsetY, relativePoint)
        ShowJournalTooltip(tooltip, index, ending, showProgress)
    end
    return tooltip
end

function tracker:ShowQuestTooltip(row)
    local index = row.quest and FindQuest(row.quest.id)
    if not index then
        self:HideQuestTooltip()
        return
    end

    local point, offsetX, relativePoint = QuestTooltipAnchor(self.panel)
    local tooltip = self:ShowQuestTooltipAt(index, self.panel, point, offsetX, 0, relativePoint,
        row.quest.ending, self.settings.showQuestObjectiveProgress)
    if tooltip then self.questTooltip, self.tooltipRow = tooltip, row end
end

function tracker:OpenQuestJournal(quest)
    trace.Event("open-journal")
    local index = FindQuest(quest.id)
    if not index then return end
    local journal = SYSTEMS:GetObject("questJournal")
    if not journal then return end
    self:HideQuestTooltip()
    journal:OpenQuestJournalToQuest(index)
end

function tracker:TravelToQuest(quest)
    trace.Event("travel-to-quest")
    local index = FindQuest(quest.id)
    if not index then return end
    self:HideQuestTooltip()
    hud.questTravel.Open(index, quest.id)
end

local function HookJournalLocation()
    local journal = ZO_QUEST_JOURNAL_QUESTS_KEYBOARD
    if not journal or not journal.RefreshDetails or not journal.bgText then return end

    local background = journal.bgText
    local label = WINDOW_MANAGER:CreateControl(NAME .. "JournalLocation", background:GetParent(), CT_LABEL)
    label:SetFont("ZoFontGameSmall")
    label:SetColor(1, 0.82, 0.46, 1)
    label:SetHeight(18)
    label:SetMaxLineCount(1)
    label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    label:SetAnchor(BOTTOMLEFT, background, TOPLEFT, 0, -5)
    label:SetAnchor(BOTTOMRIGHT, background, TOPRIGHT, 0, -5)
    label:SetHidden(true)

    SecurePostHook(journal, "RefreshDetails", function(self)
        local index = self:GetSelectedQuestIndex()
        local location = index and IsValidQuestIndex(index) and ReadLocation(index) or ""
        label:SetText(location)
        label:SetHidden(location == "")
    end)
end

function tracker.MigrateView(settings, defaultView)
    if not EMPTY_MESSAGE[settings.questTrackerView] then
        local trackedOnly = settings.questTrackerTrackedOnly
        if trackedOnly == nil then
            settings.questTrackerView = defaultView
        else
            settings.questTrackerView = trackedOnly == false and "all" or "focused"
        end
    end
    settings.questTrackerTrackedOnly = nil
end

local function ReadVisibleQuests(quests, view, sortOrder)
    if view == "focused" then
        -- ReadJournal puts the focused quest first and falls back to the first tracked quest.
        local quest = quests[1]
        return quest and (quest.focused or quest.tracked) and {quest} or {}
    end
    local visible = {}
    for _, quest in ipairs(quests) do
        if view == "all" or view == "ending" and quest.ending or view == "tracked" and (quest.focused or quest.tracked) then
            visible[#visible + 1] = quest
        end
    end
    if sortOrder == "name" or sortOrder == "ending" then
        table.sort(visible, function(left, right)
            if left.focused ~= right.focused then return left.focused end
            if sortOrder == "ending" and left.ending ~= right.ending then return left.ending end
            if sortOrder == "name" then
                local leftName, rightName = zo_strlower(left.name), zo_strlower(right.name)
                if leftName ~= rightName then return leftName < rightName end
            end
            return left.index < right.index
        end)
    end
    return visible
end

local function ReadLayout(settings, showButtons)
    local layout = {
        showButtons = showButtons,
        showTravel = showButtons and settings.showQuestTravelButton,
        actionCount = 0,
    }
    if showButtons then
        for _, action in ipairs(ROW_ACTIONS) do
            if settings[action.setting] then layout.actionCount = layout.actionCount + 1 end
        end
    end
    layout.objectiveLines = settings.showQuestObjectives and settings.questObjectiveLines or 0
    layout.detailsHeight = TITLE_HEIGHT + (settings.showQuestLocation and LOCATION_HEIGHT or 0)
        + layout.objectiveLines * OBJECTIVE_LINE_HEIGHT
    layout.buttonTop = layout.detailsHeight + 1
    local bodyHeight = layout.detailsHeight + (layout.actionCount > 0 and ROW_BUTTON_HEIGHT + 1 or 0)
    layout.travelTop = bodyHeight + 5
    if layout.showTravel then bodyHeight = layout.travelTop + ROW_BUTTON_HEIGHT end
    layout.rowHeight = bodyHeight + 13
    return layout
end

local function FooterHeight(markerToggle, viewToggle, hasPages, showExpand)
    local buttons = (markerToggle and 1 or 0) + (viewToggle and 1 or 0) + (showExpand and 1 or 0)
    local controls = buttons + (hasPages and 1 or 0)
    return buttons * FOOTER_BUTTON_HEIGHT + (hasPages and NAV_HEIGHT or 0) + math.max(0, controls - 1) * FOOTER_GAP
end

function tracker:DockScale(width)
    local scale = self.settings.questTrackerScale / 100 * hud.panelLayout:ModeScale()
    return width and math.min(scale, width / MIN_WIDTH) or scale
end

function tracker:DockTo(anchor, width, height, expanded, gap)
    if self.dock == anchor and self.dockWidth == width and self.dockHeight == height
        and self.dockExpanded == expanded and self.dockGap == gap then return end
    self.dock, self.dockWidth, self.dockHeight, self.dockExpanded = anchor, width, height, expanded
    self.dockGap = gap
    self.expand:SetHidden(not anchor)
    self.expand:SetEnabled(not expanded)
    self.expandLabel:SetText(expanded and "Expanded" or "Expand")
    self.panel:SetClampedToScreen(not anchor)
    self:Anchor()
    self:Relayout()
end

function tracker:Relayout()
    if self.hasCharacter and self.quests then self:Render(self.quests, self.renderVisible, self.filterWorldMap) end
end

function tracker:LayoutRow(row, index, layout, location)
    local style, settings = self.style, self.settings
    local width = self.layoutWidth - 2 * INSET
    row.control:SetDimensions(width, layout.rowHeight)
    style.Anchor(row.control, TOPLEFT, self.panel, INSET, INSET + (index - 1) * layout.rowHeight)
    row.details:SetDimensions(width, layout.detailsHeight)
    for _, label in ipairs({row.title, row.location, row.objective, row.travel, row.divider}) do
        label:SetWidth(width)
    end
    row.objective:SetHidden(layout.objectiveLines == 0)
    if layout.objectiveLines > 0 then
        row.objective:SetMaxLineCount(layout.objectiveLines)
        row.objective:SetHeight(layout.objectiveLines * OBJECTIVE_LINE_HEIGHT)
        style.Anchor(row.objective, TOPLEFT, row.details, 0, location == "" and TITLE_HEIGHT or TITLE_HEIGHT + LOCATION_HEIGHT)
    end

    local buttonIndex = 0
    local buttonWidth = (width - math.max(0, layout.actionCount - 1) * ROW_BUTTON_GAP) / math.max(1, layout.actionCount)
    for _, action in ipairs(ROW_ACTIONS) do
        local button = row[action.control]
        local shown = layout.showButtons and settings[action.setting]
        button:SetHidden(not shown)
        if shown then
            button:SetWidth(buttonWidth)
            style.Anchor(button, TOPLEFT, row.control, buttonIndex * (buttonWidth + ROW_BUTTON_GAP), layout.buttonTop)
            buttonIndex = buttonIndex + 1
        end
    end
    row.travel:SetHidden(not layout.showTravel)
    style.Anchor(row.travel, TOPLEFT, row.control, 0, layout.travelTop)
    style.Anchor(row.divider, TOPLEFT, row.control, 0, layout.rowHeight - 6)
end

function tracker:ResizeWidth(width)
    if width == self.layoutWidth then return end
    self.layoutWidth = width
    self.panel:SetWidth(width)
    local contentWidth = width - 2 * INSET
    self.emptyLabel:SetWidth(contentWidth)
    self.footer:SetWidth(contentWidth)
    self.navigation:SetWidth(contentWidth)
    self.viewButton:SetWidth(contentWidth)
    self.pageLabel:SetWidth(contentWidth - 96)
    self.style.Anchor(self.next, TOPLEFT, self.navigation, contentWidth - 48, 0)
end

function tracker:CreateRow()
    local style = self.style
    local colors = style.colors
    local width = self.layoutWidth - 2 * INSET
    local row = {control = style.Control(self.panel, CT_CONTROL, width, 1, 0, 0)}
    local details = style.Control(row.control, CT_CONTROL, width, TITLE_HEIGHT, 0, 0)
    row.details = details
    row.title = style.Label(details, width, TITLE_HEIGHT, 0, 0, 14, colors.text, nil, true, true)
    row.location = style.Label(details, width, LOCATION_HEIGHT, 0, TITLE_HEIGHT, 11, colors.muted, nil, false, true)
    row.location:SetMaxLineCount(1)
    row.objective = style.Label(details, width, OBJECTIVE_LINE_HEIGHT, 0, TITLE_HEIGHT, 12, colors.muted, nil, false, true)
    row.objective:SetVerticalAlignment(TEXT_ALIGN_TOP)
    details:SetMouseEnabled(true)
    details:SetHandler("OnMouseEnter", function()
        if self.settings.showQuestHoverDetails and not self.resizeDrag then
            self:HideQuestTooltip()
            self:ShowQuestTooltip(row)
        end
    end)
    details:SetHandler("OnMouseExit", function()
        if self.tooltipRow == row then self:HideQuestTooltip() end
    end)
    row.track, row.trackLabel = style.Button(row.control, width, ROW_BUTTON_HEIGHT, 0, 0,
        function() if row.quest then self:ToggleTrack(row.quest) end end, {rounded = true, stretch = true})
    row.pins, row.pinsLabel = style.Button(row.control, width, ROW_BUTTON_HEIGHT, 0, 0,
        function() if row.quest then self:ToggleQuestPins(row.quest) end end, {rounded = true, stretch = true})
    local detailsLabel
    row.detailsButton, detailsLabel = style.Button(row.control, width, ROW_BUTTON_HEIGHT, 0, 0,
        function() if row.quest then self:OpenQuestJournal(row.quest) end end, {rounded = true, stretch = true})
    detailsLabel:SetText("Details")
    local abandonLabel
    row.abandon, abandonLabel = style.Button(row.control, width, ROW_BUTTON_HEIGHT, 0, 0,
        function() if row.quest then self:ConfirmAbandon(row.quest) end end,
        {rounded = true, stretch = true, border = colors.red})
    abandonLabel:SetText("Abandon")
    local travelLabel
    row.travel, travelLabel = style.Button(row.control, width, ROW_BUTTON_HEIGHT, 0, 0,
        function() if row.quest then self:TravelToQuest(row.quest) end end, {rounded = true, stretch = true})
    travelLabel:SetText("Travel to Quest")
    BindTooltip(row.track, "Focus this quest or clear its native tracking. ESO focuses one quest at a time.")
    BindTooltip(row.pins, "Hide or restore an untracked quest's compass marker. Tracked objectives stay visible.")
    BindTooltip(row.detailsButton, "Open this quest in the journal.")
    BindTooltip(row.abandon, "Open a confirmation before abandoning this quest.")
    BindTooltip(row.travel, "Find the closest unlocked wayshrine to this quest's current objective. Activate a nearby wayshrine to travel for free.")
    row.divider = style.Backdrop(row.control, width, 1, 0, 0, colors.border, colors.border)
    return row
end

function tracker:Render(quests, visible, global)
    local panel, style, settings = self.panel, self.style, self.settings
    local view = settings.questTrackerView
    local tooltipRow = self.tooltipRow
    local tooltipQuestId = tooltipRow and tooltipRow.quest and tooltipRow.quest.id
    quests = ReadVisibleQuests(quests, view, settings.questTrackerSort)
    local questCount = #quests
    local showEmpty = questCount == 0
    visible = visible and not (showEmpty and settings.hideEmptyQuestTracker and not self.dock)
    if self.resizeDrag and not visible then self:FinishResize(false) end

    local showButtons = IsGameCameraUIModeActive()
    local layout = ReadLayout(settings, showButtons)
    local markerToggle = showButtons and settings.showQuestMarkerFilterButton
    local viewToggle = showButtons and settings.showQuestViewButton
    local showExpand = showButtons and self.dock
    local simpleFooter = FooterHeight(markerToggle, viewToggle, false, showExpand)
    local pagedFooter = FooterHeight(markerToggle, viewToggle, true, showExpand)
    local minimumContentHeight = showEmpty and EMPTY_HEIGHT or layout.rowHeight
    self.minimumHeight = 2 * INSET + minimumContentHeight + (questCount > 1 and pagedFooter or simpleFooter)
    local dockWidth = self.dockWidth
    local scale = self:DockScale(dockWidth)
    if self.dockHeight then scale = math.min(scale, self.dockHeight / self.minimumHeight) end
    panel:SetScale(scale)
    local dimensions = self.resizeDrag or settings.questTrackerDimensions
    local width = dockWidth and dockWidth / scale
        or math.max(MIN_WIDTH, math.min(dimensions and dimensions.width or DEFAULT_WIDTH, self.parent:GetWidth() / scale))
    self:ResizeWidth(width)

    local maximumHeight = (self.dockHeight or self.parent:GetHeight()) / scale
    local height = self.dockHeight and maximumHeight
        or dimensions and math.max(self.minimumHeight, math.min(dimensions.height, maximumHeight))
    local availableHeight = (height or maximumHeight) - 2 * INSET
    local pageLimit = settings.questTrackerPageLimit
    if pageLimit == 0 then pageLimit = height and math.max(1, questCount) or DEFAULT_PAGE_SIZE end
    local pageSize = math.max(1, math.min(pageLimit, math.floor((availableHeight - simpleFooter) / layout.rowHeight)))
    if pageSize < questCount then
        pageSize = math.max(1, math.min(pageLimit, math.floor((availableHeight - pagedFooter) / layout.rowHeight)))
    end

    local pages = math.max(1, math.ceil(questCount / pageSize))
    local anchorId, anchorIndex
    if self.layoutView ~= view or self.layoutSort ~= settings.questTrackerSort then
        self.page = 1
    else
        anchorId = self.pageQuestId
        if self.resizeDrag then anchorId = self.resizeDrag.startQuestId end
        if anchorId then
            for index, quest in ipairs(quests) do
                if quest.id == anchorId then
                    anchorIndex = index
                    break
                end
            end
        end
        if anchorIndex then
            self.page = math.ceil(anchorIndex / pageSize)
        elseif self.pageSize and self.pageSize ~= pageSize then
            self.page = math.floor((self.page - 1) * self.pageSize / pageSize) + 1
        end
    end
    self.layoutView, self.layoutSort = view, settings.questTrackerSort
    self.page, self.pageSize = math.min(self.page, pages), pageSize
    local first = (self.page - 1) * pageSize
    self.pageQuestId = anchorIndex and anchorId or (self.page > 1 and quests[first + 1].id or nil)
    local count = math.min(pageSize, questCount - first)

    for index = #self.rows + 1, count do self.rows[index] = self:CreateRow() end
    for index, row in ipairs(self.rows) do
        local quest = index <= count and quests[first + index] or nil
        row.quest = quest
        row.control:SetHidden(not quest)
        if quest then
            local location = settings.showQuestLocation and ReadLocation(quest.index) or ""
            self:LayoutRow(row, index, layout, location)
            style.Color(row.title, quest.focused and style.colors.gold or style.colors.text)
            row.title:SetText(quest.name)
            row.location:SetText(location)
            row.location:SetHidden(location == "")
            if settings.showQuestObjectives then row.objective:SetText(ReadObjective(quest, settings.showQuestObjectiveProgress)) end
            if showButtons and settings.showQuestTrackButton then
                row.trackLabel:SetText(quest.tracked and "Untrack" or "Track")
                row.track:SetEnabled(quest.tracked or CanTrack(TRACK_TYPE_QUEST, quest.index))
            end
            if showButtons and settings.showQuestPinsButton then
                local keepOnCompass = KeepOnCompass(quest)
                row.pinsLabel:SetText(keepOnCompass and "Shown" or (self:ShouldHide(quest, global) and "Show" or "Hide"))
                row.pins:SetEnabled(not keepOnCompass)
            end
            if showButtons and settings.showQuestAbandonButton then row.abandon:SetEnabled(CanAbandonJournalQuest(quest.index)) end
        end
    end

    self.emptyLabel:SetHidden(not showEmpty)
    if showEmpty then self.emptyLabel:SetText(EMPTY_MESSAGE[view]) end
    local footerHeight = pages > 1 and pagedFooter or simpleFooter
    local footerY = height and height - INSET - footerHeight
        or INSET + (showEmpty and EMPTY_HEIGHT or count * layout.rowHeight)
    self.footer:SetHidden(not markerToggle)
    style.Anchor(self.footer, TOPLEFT, panel, INSET, footerY)
    self.footerLabel:SetText(global and "Show Unfinished Quests" or "Hide Unfinished Quests")
    if markerToggle then footerY = footerY + FOOTER_BUTTON_HEIGHT + FOOTER_GAP end
    style.Anchor(self.navigation, TOPLEFT, panel, INSET, footerY)
    self.navigation:SetHidden(pages == 1)
    self.previous:SetEnabled(self.page > 1)
    self.next:SetEnabled(self.page < pages)
    self.pageLabel:SetText(string.format("%d / %d", self.page, pages))
    if pages > 1 then footerY = footerY + NAV_HEIGHT + FOOTER_GAP end
    style.Anchor(self.viewButton, TOPLEFT, panel, INSET, footerY)
    self.viewButton:SetHidden(not viewToggle)
    if view ~= "all" then self.previousQuestView = view end
    self.viewLabel:SetText(view == "all" and VIEW_BUTTON_LABEL[self.previousQuestView or "focused"] or "Show All Quests")
    self.layoutHeight = height or 2 * INSET + footerHeight + (showEmpty and EMPTY_HEIGHT or count * layout.rowHeight)
    panel:SetHeight(self.layoutHeight)

    self.renderVisible = visible
    visible = visible and self.modeFade ~= 0
    panel:SetAlpha(settings.opacity / 100 * (self.modeFade or 1))
    for _, grip in ipairs(self.resizeGrips) do grip:SetHidden(not visible or hud.panelLayout:IsLocked()) end
    panel:SetHidden(not visible)
    if tooltipRow and self.tooltipRow == tooltipRow then
        if settings.showQuestHoverDetails and visible and tooltipRow.quest and tooltipRow.quest.id == tooltipQuestId
            and self.questTooltip:GetOwner() == panel then
            self:ShowQuestTooltip(tooltipRow)
        else
            self:HideQuestTooltip()
        end
    end
end

function tracker:SetModeFade(fade)
    local panel = self.panel
    self.modeFade = fade
    panel:SetAlpha(self.settings.opacity / 100 * fade)
    panel:SetHidden(not self.hasCharacter or not self.renderVisible or fade == 0)
    if fade == 0 and self.tooltipRow then self:HideQuestTooltip() end
end

function tracker:ShowPage(page)
    if not self.quests then return end
    self.page, self.pageQuestId = math.max(1, page), nil
    local visible = self.settings.enabled and (self.settings.showQuestTracker or self.settings.geurtsyMode) and self.hudVisible
    self:Render(self.quests, visible, self.filterWorldMap)
end

function tracker:Refresh()
    if not self.hasCharacter then return end
    local mode = self.settings.enabled and self.settings.geurtsyMode
    local enabled = self.settings.enabled and self.settings.showQuestTracker
    local global = enabled and self.settings.hideUnfinishedQuests
    local quests = ReadJournal()
    self.quests = quests
    trace.Sample("refresh", "quests", #quests, "visible", self.hudVisible, "filter-unfinished", global)
    self.filterWorldMap = global
    self.mapHiddenQuests = {}
    local colorMarkers = self.settings.enabled
    local modeChanged = self:SyncCompassQuestMode(colorMarkers)
    local rebuildVisible = colorMarkers and (modeChanged or not self.markerQuests)
    if self.markerQuests and not colorMarkers and SetPinTint then
        C_MAP_HANDLERS:RefreshAllQuestPins()
        self.rebuiltAll = true
    end
    self.markerQuests = colorMarkers and {} or nil
    local byCharacter = self.settings.questMarkerOverrides
    byCharacter[self.character] = byCharacter[self.character] or {}
    self.overrides = byCharacter[self.character]
    self:SyncAcceptedPins(quests, enabled, global, rebuildVisible)
    self:SyncCompassOffers(global)
    for _, quest in ipairs(quests) do
        if self.markerQuests then self.markerQuests[quest.index] = quest end
        if HideByDefault(quest, global) and self.overrides[tostring(quest.id)] ~= SHOW then
            self.mapHiddenQuests[quest.index] = quest.id
        end
    end
    self:SyncCompassMarkerColors(quests)
    self:SyncWorldMap()
    self:Render(quests, (enabled or mode) and self.hudVisible, global)
    FOCUSED_QUEST_TRACKER_FRAGMENT:SetHiddenForReason(NAME,
        mode or enabled and #quests > 0 and self.settings.hideStockQuestTracker, 0, 0)
end

function tracker:SetHUDState(hasCharacter, visible)
    if self.hasCharacter == hasCharacter and self.hudVisible == visible then return end
    if hasCharacter and not self.hasCharacter then
        local character = GetCurrentCharacterId()
        if self.character ~= character then
            self.character, self.hiddenQuests = character, {}
            self.page, self.pageQuestId = 1, nil
        end
        self.rebuiltAll = true
    end
    self.hasCharacter, self.hudVisible = hasCharacter, visible
    if hasCharacter then
        self:Refresh()
    else
        -- Native pins and journal data can be between worlds at this point.
        self.panel:SetHidden(true)
    end
end

function tracker:QueueRefresh()
    if not self.hasCharacter or self.queued then return end
    self.queued = true
    zo_callLater(function()
        self.queued = false
        if self.hasCharacter then self:Refresh() end
    end, 30)
end

function tracker:RegisterEvents()
    EVENT_MANAGER:RegisterForEvent(RESIZE_UPDATE, EVENT_GLOBAL_MOUSE_UP, function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then self:FinishResize(true) end
    end)
    for _, event in ipairs({EVENT_PLAYER_ACTIVATED, EVENT_QUEST_ADDED, EVENT_QUEST_ADVANCED, EVENT_QUEST_LIST_UPDATED,
            EVENT_QUEST_CONDITION_COUNTER_CHANGED, EVENT_QUEST_CONDITION_OVERRIDE_TEXT_CHANGED,
            EVENT_QUEST_OPTIONAL_STEP_ADVANCED, EVENT_TRACKING_UPDATE}) do
        EVENT_MANAGER:RegisterForEvent(NAME, event, function() self:QueueRefresh() end)
    end
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_QUEST_REMOVED, function(_, _, _, _, _, _, id)
        if id then self.overrides[tostring(id)] = nil end
        self:QueueRefresh()
    end)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_INTERFACE_SETTING_CHANGED, function(_, settingType, settingId)
        if not self.hasCharacter or not self.settings.enabled then return end
        local questModeChanged = settingId == UI_SETTING_COMPASS_ACTIVE_QUESTS
            and tonumber(GetSetting(SETTING_TYPE_UI, UI_SETTING_COMPASS_ACTIVE_QUESTS)) ~= COMPASS_ACTIVE_QUESTS_CHOICE_ON
        local offersReenabled = settingId == UI_SETTING_COMPASS_QUEST_GIVERS and self.filterWorldMap
            and GetSetting_Bool(settingType, settingId)
        if questModeChanged or offersReenabled then self:QueueRefresh() end
    end)
    EVENT_MANAGER:AddFilterForEvent(NAME, EVENT_INTERFACE_SETTING_CHANGED, REGISTER_FILTER_SETTING_SYSTEM_TYPE, SETTING_TYPE_UI)
    FOCUSED_QUEST_TRACKER:RegisterCallback("QuestTrackerAssistStateChanged", function() self:QueueRefresh() end)
    FOCUSED_QUEST_TRACKER:RegisterCallback("QuestTrackerTrackingStateChanged", function() self:QueueRefresh() end)
    C_MAP_HANDLERS:RegisterCallback("RefreshedSingleQuestPins", function(index)
        self.rebuiltQuest[index] = true
        self:QueueRefresh()
    end)
    C_MAP_HANDLERS:RegisterCallback("RefreshedAllQuestPins", function()
        self.rebuiltAll = true
        self:QueueRefresh()
    end)
    CALLBACK_MANAGER:RegisterCallback("OnWorldMapChanged", function() self:SyncWorldMap() end)
    SecurePostHook(ZO_MapPin, "SetData", function(pin, pinType)
        -- A pooled pin has its base tint set by ESO again when it gets new data.
        self.mapMarkerColors[pin] = nil
        self.hiddenMapPins[pin] = nil
        self:SyncWorldMapMarkerColor(pin, pinType)
    end)
    SecurePostHook(ZO_MapPin, "SetLocation", function(pin)
        if not self.hasCharacter or (not self.filterWorldMap and not self.hiddenMapPins[pin]) then return end
        local pinType, tag = pin:GetPinTypeAndTag()
        self:SyncWorldMapPinVisibility(pin, pinType, tag)
    end)
    WORLD_MAP_QUEST_BREADCRUMBS:RegisterCallback("QuestAvailable", function() self:QueueRefresh() end)
    SecurePostHook(WORLD_MAP_MANAGER, "RefreshSuggestionPins", function() self:SyncWorldMap() end)
end

function tracker:Initialize(parent, settings, style, expand)
    self.parent, self.settings, self.style = parent, settings, style
    self.hasCharacter, self.hudVisible = false, false
    self.page, self.overrides, self.hiddenQuests, self.hiddenMapPins = 1, {}, {}, {}
    self.mapMarkerColors = setmetatable({}, {__mode = "k"})
    self.rebuiltAll, self.rebuiltQuest = false, {}
    self.offerTypes = {
        [MAP_PIN_TYPE_QUEST_OFFER] = true,
        [MAP_PIN_TYPE_QUEST_OFFER_REPEATABLE] = true,
        [MAP_PIN_TYPE_QUEST_OFFER_ZONE_STORY] = true,
        [MAP_PIN_TYPE_TRACKED_QUEST_OFFER_ZONE_STORY] = true,
    }
    self.endingTypes = {
        [MAP_PIN_TYPE_QUEST_ENDING] = true,
        [MAP_PIN_TYPE_QUEST_REPEATABLE_ENDING] = true,
        [MAP_PIN_TYPE_QUEST_ZONE_STORY_ENDING] = true,
        [MAP_PIN_TYPE_TRACKED_QUEST_ENDING] = true,
        [MAP_PIN_TYPE_TRACKED_QUEST_REPEATABLE_ENDING] = true,
        [MAP_PIN_TYPE_TRACKED_QUEST_ZONE_STORY_ENDING] = true,
        [MAP_PIN_TYPE_ASSISTED_QUEST_ENDING] = true,
        [MAP_PIN_TYPE_ASSISTED_QUEST_REPEATABLE_ENDING] = true,
        [MAP_PIN_TYPE_ASSISTED_QUEST_ZONE_STORY_ENDING] = true,
    }
    local panel = style.Control(parent, CT_CONTROL, DEFAULT_WIDTH, 72, 0, 0)
    self.panel = panel
    panel:SetHidden(true)
    panel:SetClampedToScreen(true)
    panel:SetHandler("OnEffectivelyHidden", function()
        self:FinishResize(false)
        self:HideQuestTooltip()
    end)
    local background = style.Backdrop(panel, DEFAULT_WIDTH, 72, 0, 0, style.colors.panel, style.colors.border)
    background:ClearAnchors()
    background:SetAnchorFill(panel)
    style.RoundPanel(background, CORNER_RADIUS, CORNER_INSET)

    self:Anchor()

    self.rows = {}
    local width = DEFAULT_WIDTH - 2 * INSET
    self.emptyLabel = style.Label(panel, width, EMPTY_HEIGHT, INSET, INSET, 12, style.colors.muted, nil, false, true)
    self.footer, self.footerLabel = style.Button(panel, width, FOOTER_BUTTON_HEIGHT, INSET, INSET, function()
        settings.hideUnfinishedQuests = not settings.hideUnfinishedQuests
        self:Refresh()
    end, {rounded = true, stretch = true})
    BindTooltip(self.footer, "Filter unfinished quests and native quest offers. Focused quests, turn-ins and explicit Show choices stay visible.")
    self.navigation = style.Control(panel, CT_CONTROL, width, NAV_HEIGHT, INSET, 0)
    local previous, previousLabel = style.Button(self.navigation, 48, 20, 0, 0, function()
        self:ShowPage(self.page - 1)
    end, {rounded = true})
    local next, nextLabel = style.Button(self.navigation, 48, 20, width - 48, 0, function()
        self:ShowPage(self.page + 1)
    end, {rounded = true})
    self.previous, self.next = previous, next
    previousLabel:SetText("Prev")
    nextLabel:SetText("Next")
    self.pageLabel = style.Label(self.navigation, width - 96, 20, 48, 0, 11, style.colors.muted, TEXT_ALIGN_CENTER, false, true)
    self.viewButton, self.viewLabel = style.Button(panel, width, FOOTER_BUTTON_HEIGHT, INSET, 0, function()
        settings.questTrackerView = settings.questTrackerView == "all" and (self.previousQuestView or "focused") or "all"
        self:Refresh()
    end, {rounded = true, stretch = true})
    self.expand, self.expandLabel = style.Button(panel, 74, FOOTER_BUTTON_HEIGHT, 0, 0, expand, {rounded = true})
    self.expand:ClearAnchors()
    self.expand:SetAnchor(BOTTOMRIGHT, panel, BOTTOMRIGHT, -INSET, -INSET)
    self.expand:SetHidden(true)
    self.resizeGrips = {
        self:CreateResizeGrip(TOPLEFT, -1, -1), self:CreateResizeGrip(TOPRIGHT, 1, -1),
        self:CreateResizeGrip(BOTTOMLEFT, -1, 1), self:CreateResizeGrip(BOTTOMRIGHT, 1, 1),
    }

    ZO_Dialogs_RegisterCustomDialog(ABANDON_DIALOG, {
        gamepadInfo = {dialogType = GAMEPAD_DIALOGS.BASIC},
        title = {text = "Abandon quest?"},
        mainText = {text = function(dialog)
            return string.format('Abandon "%s"? Progress on this quest will be lost.', dialog.data.name)
        end},
        buttons = {
            {text = "Abandon", callback = function(dialog)
                if not self.hasCharacter or self.character ~= dialog.data.character then return end
                local index = FindQuest(dialog.data.id)
                if index and CanAbandonJournalQuest(index) then AbandonQuest(index) end
            end},
            {text = SI_DIALOG_CANCEL},
        },
    })
    HookJournalLocation()
    self:RegisterEvents()
end
