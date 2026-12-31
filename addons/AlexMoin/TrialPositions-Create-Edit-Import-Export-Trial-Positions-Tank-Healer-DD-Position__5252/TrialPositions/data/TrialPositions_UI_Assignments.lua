-- TrialPositions_UI_Assignments.lua
-- Assignment context menus, row actions, drag-and-drop and trial rendering.

local TP = TrialPositions
local UI = TP.UI
local getThemedFont = TP.GetThemedFont

local function getManualAssignmentRoleInfo(zoneId, mechKey, positionIndex)
    local requiredRoleId = TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex)
    local requiredRoleLabel = TP.GetRoleLabelForRoleId(requiredRoleId) or "DD"
    return requiredRoleId, requiredRoleLabel
end

local function formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    local actualRoleLabel = candidate.roleLabel or "Role unknown"
    local label = string.format("%s [%s]", candidate.name, actualRoleLabel)
    local enforceRole = requiredRoleLabel ~= "Any"
    local roleMismatch = enforceRole and candidate.roleId ~= requiredRoleId

    if enforceRole then
        if not candidate.roleId then
            label = label .. string.format(" (%s slot not verified)", requiredRoleLabel)
        elseif roleMismatch then
            label = label .. string.format(" (not %s slot)", requiredRoleLabel)
        end
    end
    if candidate.isDead then
        label = label .. " (dead)"
    end

    local tone = roleMismatch and "warning" or (candidate.isDead and "muted" or nil)
    return label, tone
end

function UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    return formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
end

function UI:ShowAssignmentPlayerContextMenu(context)
    if type(context) ~= "table" or type(context.playerName) ~= "string"
        or type(context.positionIndex) ~= "number" then
        return false
    end

    local playerName = context.playerName
    local positionName = context.positionName or "player"
    local currentRequiredRoleId = context.currentRequiredRoleId
    local currentRequiredRoleLabel = context.currentRequiredRoleLabel or "DD"
    local currentLocked = context.currentLocked == true
    local positions = context.positions or {}
    local playerUnitTag = TP.GetUnitTagByName(playerName)
    local playerRoleId = playerUnitTag and TP.GetGroupMemberRole(playerUnitTag) or nil
    local candidates = TP.GetManualAssignmentCandidates(playerName)
    local entries = {}
    local lockedPlayers = {}

    for _, position in ipairs(positions) do
        if position.locked and position.playerName and position.playerName ~= "@Missing" then
            lockedPlayers[position.playerName] = true
        end
    end

    if IsUnitGroupLeader("player") then
        table.insert(entries, {
            label = "Kick " .. playerName .. " From Group",
            tone = "danger",
            callback = function()
                local unitTag = TP.GetUnitTagByName(playerName)
                if not unitTag then
                    TP.NotifyWarning("TP-GROUP-001")
                    return
                end
                GroupKick(unitTag)
            end,
        })
        table.insert(entries, {separator = true})
    end

    table.insert(entries, {
        label = currentLocked and "Unlock player" or "Lock player",
        tone = currentLocked and "success" or "warning",
        callback = function()
            if context.onLockChanged then context.onLockChanged(not currentLocked) end
        end,
    })
    table.insert(entries, {
        label = currentLocked and "Remove this assignment (unlock first)" or "Remove this assignment",
        tone = "danger",
        disabled = currentLocked,
        callback = function()
            if context.onRemove then context.onRemove() end
        end,
    })
    table.insert(entries, {separator = true})

    table.insert(entries, {label = "Assign " .. playerName .. " to", header = true})
    for _, position in ipairs(positions) do
        local targetIndex = position.index
        if targetIndex ~= context.positionIndex then
            local targetRoleLabel = position.requiredRoleLabel or "DD"
            local targetRoleId = position.requiredRoleId
            local roleMismatch = playerRoleId ~= nil
                and targetRoleId ~= nil and playerRoleId ~= targetRoleId
            local label = string.format("Assign to [%s] [%s slot]", position.name, targetRoleLabel)
            if playerRoleId == nil and targetRoleId ~= nil then
                label = label .. " (role unknown)"
            end
            table.insert(entries, {
                label = label,
                tone = roleMismatch and "warning" or nil,
                disabled = currentLocked or position.locked == true,
                callback = function()
                    if context.onAssign then context.onAssign(targetIndex) end
                end,
            })
        end
    end

    table.insert(entries, {separator = true})
    table.insert(entries, {label = "Replace " .. tostring(positionName) .. " with", header = true})
    for _, candidate in ipairs(candidates) do
        if candidate.name ~= playerName then
            local candidateName = candidate.name
            local candidateLabel, tone = formatManualAssignmentCandidate(
                candidate, currentRequiredRoleId, currentRequiredRoleLabel)
            table.insert(entries, {
                label = candidateLabel,
                tone = tone,
                disabled = currentLocked or lockedPlayers[candidateName] == true,
                callback = function()
                    if context.onReplace then context.onReplace(candidateName) end
                end,
            })
        end
    end

    table.insert(entries, {separator = true})
    table.insert(entries, {
        label = "Whisper player",
        callback = function()
            if context.onWhisper then
                context.onWhisper()
            else
                local unitTag = TP.GetUnitTagByName(playerName)
                if unitTag then
                    TP.StartWhisperAssignment(playerName, positionName)
                else
                    TP.NotifyWarning("TP-GROUP-002")
                end
            end
        end,
    })

    self:ShowThemedMenu(context.anchorControl or GuiRoot, entries, {width = 320})
    return true
end

local function showPlayerContextMenu(playerName, currentZoneId, mechKey, positionIndex, anchorControl, positionLabel)
    if not playerName then return end

    local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechKey)
    local isKnot = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
    local isHoF = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
    local mechPositions = TP.GetMechanicPositions(currentZoneId, mechKey) or {}
    local savedEntries = TP.savedAssignments
        and TP.savedAssignments[currentZoneId]
        and TP.savedAssignments[currentZoneId][mechKey]
    local currentEntry = savedEntries and savedEntries[positionIndex]
    local currentRequiredRoleId, currentRequiredRoleLabel = getManualAssignmentRoleInfo(
        currentZoneId, mechKey, positionIndex)
    local positions = {}

    for index, name in ipairs(mechPositions) do
        local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
            currentZoneId, mechKey, index)
        local row = savedEntries and savedEntries[index]
        positions[#positions + 1] = {
            index = index,
            name = name,
            requiredRoleId = requiredRoleId,
            requiredRoleLabel = requiredRoleLabel,
            locked = row and row.locked == true or false,
            playerName = row and row.name or nil,
        }
    end

    UI:ShowAssignmentPlayerContextMenu({
        playerName = playerName,
        positionName = positionLabel or mechPositions[positionIndex] or "player",
        positionIndex = positionIndex,
        anchorControl = anchorControl,
        currentLocked = currentEntry and currentEntry.locked == true or false,
        currentRequiredRoleId = currentRequiredRoleId,
        currentRequiredRoleLabel = currentRequiredRoleLabel,
        positions = positions,
        onLockChanged = function(locked)
            if isKnot then
                TP.SetKnotPositionLocked(mechKey, positionIndex, locked)
            elseif isHoF then
                TP.SetHoFPositionLocked(positionIndex, locked)
            else
                TP.SetAssignmentLocked(currentZoneId, mechKey, positionIndex, locked)
            end
        end,
        onRemove = function()
            TP.ClearBuiltInAssignment(currentZoneId, mechKey, positionIndex)
        end,
        onAssign = function(targetIndex)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, targetIndex, playerName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(targetIndex, playerName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, targetIndex, playerName, true, true)
            end
        end,
        onReplace = function(candidateName)
            if isKnot then
                TP.OverrideKnotAssignment(mechKey, positionIndex, candidateName, true)
            elseif isHoF then
                TP.OverrideHoFAssignment(positionIndex, candidateName, true)
            else
                TP.OverrideAssignment(currentZoneId, mechKey, positionIndex, candidateName, true, true)
            end
        end,
    })
end

local ASSIGNMENT_CHAT_TOOLTIP_WIDTH = 236
local ASSIGNMENT_CHAT_TOOLTIP_HEIGHT = 28

function UI:HideAssignmentChatTooltip()
    self.assignmentChatTooltipOpen = false
    self.assignmentChatTooltipAnchor = nil
    if self.assignmentChatTooltip then
        self.assignmentChatTooltip:SetHidden(true)
    end
end

function UI:EnsureAssignmentChatTooltip()
    if self.assignmentChatTooltip then return self.assignmentChatTooltip end

    local tooltip = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsAssignmentChatTooltip")
    tooltip:SetDimensions(ASSIGNMENT_CHAT_TOOLTIP_WIDTH, ASSIGNMENT_CHAT_TOOLTIP_HEIGHT)
    tooltip:SetHidden(true)
    tooltip:SetMovable(false)
    tooltip:SetMouseEnabled(false)
    tooltip:SetClampedToScreen(true)
    if tooltip.SetDrawTier and DT_MEDIUM then tooltip:SetDrawTier(DT_MEDIUM) end
    if tooltip.SetDrawLayer and DL_OVERLAY then tooltip:SetDrawLayer(DL_OVERLAY) end
    if tooltip.SetDrawLevel then tooltip:SetDrawLevel(9400) end

    local background = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_BACKDROP)
    background:SetAnchorFill(tooltip)
    background:SetEdgeTexture(nil, 1, 1, 1)
    background:SetDrawLevel(0)
    background:SetMouseEnabled(false)

    local icon = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_TEXTURE)
    icon:SetDimensions(12, 12)
    icon:SetAnchor(LEFT, tooltip, LEFT, 9, 0)
    icon:SetTexture("TrialPositions/data/textures/assignment_send.dds")
    icon:SetDrawLevel(2)
    icon:SetMouseEnabled(false)

    local label = WINDOW_MANAGER:CreateControl(nil, tooltip, CT_LABEL)
    label:SetAnchor(TOPLEFT, tooltip, TOPLEFT, 28, 0)
    label:SetAnchor(BOTTOMRIGHT, tooltip, BOTTOMRIGHT, -8, 0)
    label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    label:SetText("Prepare assignments in group chat")
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(1, 1, 1, 1)
    label:SetDrawLevel(3)
    label:SetMouseEnabled(false)

    tooltip.bg = background
    tooltip.icon = icon
    tooltip.label = label
    self.assignmentChatTooltip = tooltip
    self:RegisterScalableMenu(tooltip)

    local fragment = ZO_HUDFadeSceneFragment:New(tooltip, nil, 0)
    fragment:SetConditional(function()
        local action = self.assignmentChatTooltipAnchor
        return self.assignmentChatTooltipOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsControlHidden()
            and action and not action:IsHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.assignmentChatTooltipFragment = fragment
    return tooltip
end

function UI:ShowAssignmentChatTooltip(anchorControl, palette)
    if not anchorControl then return end
    local tooltip = self:EnsureAssignmentChatTooltip()
    local p = palette or self:GetPalette()
    local width = anchorControl.tpTooltipWidth or ASSIGNMENT_CHAT_TOOLTIP_WIDTH
    local height = anchorControl.tpTooltipHeight or ASSIGNMENT_CHAT_TOOLTIP_HEIGHT
    tooltip:SetDimensions(width, height)

    self:SetBackdropPalette(tooltip.bg, p.header, p.headerEdge)
    tooltip.icon:SetTexture(anchorControl.tpTooltipIcon or "TrialPositions/data/textures/assignment_send.dds")
    tooltip.label:SetText(anchorControl.tpTooltipText or "Prepare assignments in group chat")
    tooltip.icon:SetColor(self:GetReadableIconColor(
        p.header, p.text or p.title or p.accent))
    if tooltip.icon.SetAlpha then tooltip.icon:SetAlpha(1) end
    tooltip.label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    tooltip.label:SetColor(unpack(p.text or p.title))
    tooltip:SetAlpha(self:GetWindowRootAlpha())

    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local rootRight = rootLeft + rootWidth
    local rootBottom = rootTop + rootHeight
    local panelLeft = (self.window and self.window.GetLeft and self.window:GetLeft()) or (rootLeft + 20)
    local panelRight = (self.window and self.window.GetRight and self.window:GetRight()) or (panelLeft + 280)
    local panelTop = (self.window and self.window.GetTop and self.window:GetTop()) or (rootTop + 20)
    local scale = self:GetMenuScalePercent() / 100
    local scaledWidth = width * scale
    local scaledHeight = height * scale
    local gap = 7
    local screenPadding = 4

    local x = panelRight + gap
    if x + scaledWidth > rootRight - screenPadding then
        x = panelLeft - scaledWidth - gap
    end

    if x < rootLeft + screenPadding then
        x = rootRight - scaledWidth - screenPadding
    end
    x = math.max(rootLeft + screenPadding, math.min(x, rootRight - scaledWidth - screenPadding))

    local y = panelTop + 4
    y = math.max(rootTop + screenPadding, math.min(y, rootBottom - scaledHeight - screenPadding))

    tooltip:ClearAnchors()
    tooltip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
    if not self:CanShowTransientPopup(self.window) then return end
    self.assignmentChatTooltipAnchor = anchorControl
    self.assignmentChatTooltipOpen = true
    tooltip:SetHidden(false)
    if tooltip.BringToTop then tooltip:BringToTop() end
end

function UI:HideAssignmentChatAction()
    self:HideAssignmentChatTooltip()
    if self.assignmentChatAction then self.assignmentChatAction:SetHidden(true) end
    if self.assignmentShuffleAction then self.assignmentShuffleAction:SetHidden(true) end
end

local function applyHeaderAppearance(action, hovered)
    local palette = action.tpBinding.palette
    local self = action.tpBinding.self
    local defaultSurface = palette.typography == "light"
        and (palette.activeRow or palette.header or palette.row)
        or palette.row

    local surface = hovered and palette.hoverRow or defaultSurface
    local edge = hovered and palette.hoverEdge or palette.activeEdge
    local preferredIconColor = hovered
        and (palette.hoverText or palette.text)
        or (palette.text or palette.activeText or palette.accent)
    action.background:SetCenterColor(unpack(surface))
    action.background:SetEdgeColor(unpack(edge))
    action.icon:SetColor(self:GetReadableIconColor(surface, preferredIconColor))
    if action.icon.SetAlpha then action.icon:SetAlpha(1) end
end

local function onHeaderMouseEnter(control)
    local row = control.tpBinding
    local action, palette, self = row.action, row.palette, row.self
    applyHeaderAppearance(action, true)
    self:ShowAssignmentChatTooltip(action, palette)
end

local function onHeaderMouseExit(control)
    local row = control.tpBinding
    local self = row.self
    applyHeaderAppearance(control, false)
    self:HideAssignmentChatTooltip()
end

local function onHeaderMouseUp(control, mouseButton, upInside)
    local row = control.tpBinding
    local self, allowRightClick, callback = row.self, row.allowRightClick, row.callback
    if not upInside then return end
    local isLeftClick = mouseButton == MOUSE_BUTTON_INDEX_LEFT
    local isAllowedRightClick = allowRightClick == true
        and mouseButton == MOUSE_BUTTON_INDEX_RIGHT
    if isLeftClick or isAllowedRightClick then
        self:HideAssignmentChatTooltip()

        if isAllowedRightClick then
            PlaySound("Click")
        end
        callback(mouseButton)
    end
end

function UI:ShowAssignmentHeaderAction(actionKey, anchorControl, callback, palette,
    texturePath, tooltipText, rightOffset, allowRightClick, tooltipWidth, tooltipHeight)
    if not anchorControl or not callback or not palette or not self.container then return end

    local action = self[actionKey]
    if not action then

        action = WINDOW_MANAGER:CreateControl(nil, anchorControl, CT_BUTTON)
        action:SetDimensions(26, 24)
        action:SetMouseEnabled(true)
        action:SetDrawLevel(6)
        if action.SetClickSound then action:SetClickSound("Click") end

        local background = WINDOW_MANAGER:CreateControl(nil, action, CT_BACKDROP)
        background:SetAnchorFill(action)
        background:SetEdgeTexture(nil, 1, 1, 1)
        background:SetDrawLevel(7)
        background:SetMouseEnabled(false)

        local icon = WINDOW_MANAGER:CreateControl(nil, action, CT_TEXTURE)
        icon:SetDimensions(14, 14)
        icon:SetAnchor(CENTER, action, CENTER, 0, 0)
        icon:SetDrawLevel(8)
        icon:SetMouseEnabled(false)

        action.background = background
        action.icon = icon
        self[actionKey] = action
    end

    if action.GetParent and action:GetParent() ~= anchorControl and action.SetParent then
        action:SetParent(anchorControl)
    end
    action:SetDrawLevel(6)
    action.background:SetDrawLevel(7)
    action.icon:SetDrawLevel(8)
    action:ClearAnchors()
    action:SetAnchor(RIGHT, anchorControl, RIGHT, rightOffset, 0)
    action:SetDimensions(26, 24)
    action:SetMouseEnabled(true)
    action.icon:SetHidden(false)
    action.icon:SetTexture(texturePath)
    action.tpTooltipIcon = texturePath
    action.tpTooltipText = tooltipText
    action.tpTooltipWidth = tooltipWidth
    action.tpTooltipHeight = tooltipHeight

    local binding = action.tpBinding
    if not binding then
        binding = {}
        action.tpBinding = binding
        action:SetHandler("OnMouseEnter", onHeaderMouseEnter)
        action:SetHandler("OnMouseExit", onHeaderMouseExit)
        action:SetHandler("OnMouseUp", onHeaderMouseUp)
    end
    binding.action = action
    binding.palette = palette
    binding.self = self
    binding.allowRightClick = allowRightClick
    binding.callback = callback
    applyHeaderAppearance(action, false)
    action:SetHidden(false)
end

function UI:ShowsSendButton()
    return not TP.SV or TP.SV.showAssignmentChatButton ~= false
end

function UI:AssignmentTitleRightInset()
    return self:ShowsSendButton() and -68 or -38
end

function UI:ShowAssignmentChatAction(anchorControl, callback, palette)
    if not self:ShowsSendButton() then
        if self.assignmentChatAction then self.assignmentChatAction:SetHidden(true) end
        return
    end
    self:ShowAssignmentHeaderAction("assignmentChatAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_send.dds",
        "Prepare assignments in group chat", -4)
end

function UI:ShowAssignmentShuffleAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentShuffleAction", anchorControl, function(mouseButton)
        -- Manual shuffles must use a fresh roster even if an event was missed.
        TP.InvalidateGroupSnapshot()
        callback(mouseButton)
    end, palette,
        "TrialPositions/data/textures/assignment_shuffle.dds",
        "Left-click: Shuffle unlocked\nRight-click: Reset & shuffle all", self:ShowsSendButton() and -34 or -4, true, 284, 42)
end

function UI:BeginAssignmentDrag(control, contextKey, kind, zoneId, mechKey, trialKey,
    mechanicId, positionIndex, playerName)
    if type(playerName) ~= "string" or playerName == "@Missing"
        or not control or not contextKey then return false end
    self.assignmentDrag = {
        sourceControl = control,
        contextKey = contextKey,
        kind = kind,
        zoneId = zoneId,
        mechKey = mechKey,
        trialKey = trialKey,
        mechanicId = mechanicId,
        sourceIndex = positionIndex,
        sourceName = playerName,
    }
    return true
end

function UI:TrackAssignmentDragTarget(control, contextKey, positionIndex, palette, baseColor)
    local drag = self.assignmentDrag
    if not drag or drag.contextKey ~= contextKey then return false end

    if drag.targetControl and drag.targetControl ~= control and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if positionIndex == drag.sourceIndex then
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
        return false
    end

    drag.targetControl = control
    drag.targetIndex = positionIndex
    drag.targetBaseColor = baseColor
    control:SetColor(unpack(palette.accent or palette.activeMark or palette.hoverText))
    return true
end

function UI:ClearAssignmentDragTarget(control, baseColor)
    local drag = self.assignmentDrag
    if drag and drag.targetControl == control then
        control:SetColor(unpack(baseColor or drag.targetBaseColor or self:GetPalette().text))
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
    end
end

function UI:FinishAssignmentDrag(control, mouseButton)
    local drag = self.assignmentDrag
    if not drag or drag.sourceControl ~= control then return false end
    self.assignmentDrag = nil
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not drag.targetIndex
        or drag.targetIndex == drag.sourceIndex then
        return false
    end

    if drag.kind == "builtin" then
        TP.MoveBuiltInAssignment(drag.zoneId, drag.mechKey,
            drag.sourceIndex, drag.targetIndex, drag.sourceName)
    elseif drag.kind == "custom" then
        TP.OverrideCustomAssignment(drag.trialKey, drag.mechanicId,
            drag.targetIndex, drag.sourceName, true, true)
    end
    return true
end

function UI:CancelAssignmentDrag()
    local drag = self.assignmentDrag
    if not drag then return end
    if drag.targetControl and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
    end
    self.assignmentDrag = nil
end

function UI:ClearButtons()
    if self.customTitleList then
        self.customTitleList.rebuilding = true
        self.customTitleList:SetRows({}, nil)
    end
    self.lastRenderedRoster = nil
    self.managementPalette = nil

    if self.assignmentRowLabels then
        for _, label in ipairs(self.assignmentRowLabels) do
            local row = label.tpBinding
            if row then
                row.assignment, row.entry = nil, nil
                row.mechanic, row.definition = nil, nil
            end
        end
        ZO_ClearNumericallyIndexedTable(self.assignmentRowLabels)
    end
    self:CancelAssignmentDrag()
    self:HideAssignmentChatAction()
    self:HidePlayerAssignmentDropdown()
    self:HideThemedMenu()
    self:HideTrialDropdown()
    self.buttons = self.buttons or {}
    for _, btn in ipairs(self.buttons) do
        if btn then btn:SetHidden(true) end
    end
    ZO_ClearNumericallyIndexedTable(self.buttons)
end

function UI:ShouldExpandMechanic(mechName, savedZone)

    if self.assignmentsManuallyCollapsed then return false end
    if self.activeTab == "builtIn" and self:GetSelectedCustomMechanicId(self.myAssignmentsTrialKey) then
        return false
    end

    local entries = savedZone and savedZone[mechName]
    local hasConfiguredSlots = type(entries) == "table" and #entries > 0
    return hasConfiguredSlots
        and (TP.lastMechanicShown == nil or TP.lastMechanicShown == mechName)
end

function UI:GetSelectedZoneId()
    if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if actualZoneId then
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
        return actualZoneId
    end
    local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
    self.selectedZoneId = defaultZoneId
    self.zoneSelectionSource = "alphabetical"
    return defaultZoneId
end

function UI:ResolveSelectionForOpen()
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    if not actualZoneId then

        if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
            return self.selectedZoneId
        end
        return self:GetSelectedZoneId()
    end

    if self.zoneSelectionSource == "manual" and self.selectedZoneId
        and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end

    self.selectedZoneId = actualZoneId
    self.zoneSelectionSource = "zone"
    return actualZoneId
end

function UI:SetSelectedTrial(selection, isManual)
    local non_trial = selection == TP.NON_TRIALS_KEY
    local zone = tonumber(selection)
    if not non_trial and not TP.IsSupportedTrialZone(zone) then return end
    self:HideTrialDropdown()
    if not non_trial then self.selectedZoneId = zone end
    self.zoneSelectionSource = (non_trial or isManual) and "manual" or "zone"
    self.myAssignmentsTrialKey = non_trial and TP.NON_TRIALS_KEY or TP.GetCustomTrialKeyForZone(zone)
    if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
    self.customLastMechanicId = nil
    TP.lastMechanicShown = nil
    self.assignmentsManuallyCollapsed = false
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    elseif TP.UpdateGroupEventSubscriptions then
        TP.UpdateGroupEventSubscriptions()
    end
    if non_trial then return true end
end

function UI:HandlePlayerActivated(deferRefresh)
    local previousZoneId = self.selectedZoneId
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId()
    local zoneChanged = false
    if actualZoneId then

        local selectedGroupKey = TP.GetCustomTrialKeyForZone
            and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
        zoneChanged = actualZoneId ~= previousZoneId or self.myAssignmentsTrialKey ~= selectedGroupKey
        if zoneChanged then
            self:HideTrialDropdown()
            TP.lastMechanicShown = nil
            self.assignmentsManuallyCollapsed = false
            self.customLastMechanicId = nil
            TP.lastCustomMechanicShown = nil
            self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
            if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        end
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
    else

        if not self.selectedZoneId or not TP.IsSupportedTrialZone(self.selectedZoneId) then
            local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
            zoneChanged = defaultZoneId ~= previousZoneId
            if defaultZoneId then
                self.selectedZoneId = defaultZoneId
                self.zoneSelectionSource = "alphabetical"
            end
            if zoneChanged then
                TP.lastMechanicShown = nil
                self.assignmentsManuallyCollapsed = false
                self.customLastMechanicId = nil
                TP.lastCustomMechanicShown = nil

                if self.myAssignmentsTrialKey ~= TP.NON_TRIALS_KEY then
                    self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                        and TP.GetCustomTrialKeyForZone(defaultZoneId) or nil
                    if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
                end
            end
        end
    end

    if (not deferRefresh or zoneChanged) and self.panelEnabled
        and self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

function UI:PopulateMechanicList()
    if not self.window or not self.container then self:Create() end
    local manage = self.activeTab == "custom"

    if manage and self.managementPalette and self.managementPalette == self:GetPalette() then
        self:HideTransientPopups()
        self:ApplyAdaptivePanelWidth()
        self:UpdatePanelMouseInteractionForUIMode()
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return
    end
    local key, scroll
    if not manage then
        -- Group listeners are deliberately inactive during closed or unselected views.
        -- Refresh on demand before rendering any saved rows in those views.
        if TP.GroupRuntime and not TP.GroupRuntime.IsActive() then TP.InvalidateGroupSnapshot() end
        key = self.myAssignmentsTrialKey
        if key ~= TP.NON_TRIALS_KEY then
            key = TP.GetCustomTrialKeyForZone(self:GetSelectedZoneId())
        end
        if not key or not TP.GetCustomTrialName(key) then
            key = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
        end
        self.myAssignmentsTrialKey = key
        if TP.SV then TP.SV.myAssignmentsTrialKey = key end
        scroll = self:BeginMyAssignmentsRefresh(key)
    end
    self:ClearButtons()
    self:BeginListControlReuse()
    self:BeginAdaptiveWidthLayout()
    self:UpdateCustomTabAppearance()
    if manage then
        self:BuildManagementRows()
        self.managementPalette = self:GetPalette()
    else
        self:BuildTrialRows()
        if key then
            local start_y = self.contentHeight - 40
            local standalone = key == TP.NON_TRIALS_KEY
            local final_y = self:AppendCustomRows(key, start_y, standalone, standalone)
            self.contentHeight = self.contentHeight + math.max(0, final_y - start_y + 10)
        end
    end
    self:ApplyAdaptivePanelWidth()
    self:ApplyOpacity()
    if not manage then self:EndMyAssignmentsRefresh(scroll) end
    if self.customTitleList then
        self.customTitleList.rebuilding = false
        self.customTitleList:RefreshVisible()
    end
    self:UpdatePanelMouseInteractionForUIMode()
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
end

local function onSelectorMouseEnter(control)
    local row = control.tpBinding
    local p, trialLabel = row.p, row.trialLabel
    trialLabel:SetColor(unpack(p.hoverText))
end

local function onSelectorMouseExit(control)
    local row = control.tpBinding
    local p, trialLabel = row.p, row.trialLabel
    trialLabel:SetColor(unpack(p.zoneText))
end

local function onSelectorMouseUp(control, mouseButton, upInside)
    local row = control.tpBinding
    local self, trialSelector = row.self, row.trialSelector
    if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
    self:ShowTrialDropdown(trialSelector)
end

-- Shared handlers read the current assignment context from the control.
local function onSlotMouseDown(control, button)
    local row = control.tpBinding
    if not row.entry then return end
    local self, dragContextKey, currentZoneId = row.self, row.dragContextKey, row.currentZoneId
    local mechName, positionNumber, playerName = row.mechName, row.positionNumber, row.playerName
    if button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= "@Missing" then
        self:BeginAssignmentDrag(control, dragContextKey, "builtin",
            currentZoneId, mechName, nil, nil, positionNumber,
            playerName)
    end
end

local function onSlotMouseUp(control, button, upInside)
    local row = control.tpBinding
    if not row.entry then return end
    local self, currentZoneId, mechName = row.self, row.currentZoneId, row.mechName
    local positionNumber, playerName, positionName = row.positionNumber, row.playerName, row.positionName
    local myName = row.myName
    if self:FinishAssignmentDrag(control, button) then return end
    if not upInside then return end
    if playerName == "@Missing" then
        if button == MOUSE_BUTTON_INDEX_LEFT or button == MOUSE_BUTTON_INDEX_RIGHT then
            local strategy = TP.GetMechanicAssignmentStrategy(currentZoneId, mechName)
            local isKnotPosition = strategy == TP.ASSIGNMENT_STRATEGIES.KNOT
            local isHoFPosition = strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
            local requiredRoleId, requiredRoleLabel = getManualAssignmentRoleInfo(
                currentZoneId, mechName, positionNumber)
            local entries = {}
            for _, candidate in ipairs(TP.GetManualAssignmentCandidates()) do
                local candidateName = candidate.name
                local candidateLabel, tone = formatManualAssignmentCandidate(
                    candidate, requiredRoleId, requiredRoleLabel)
                table.insert(entries, {
                    label = candidateLabel,
                    tone = tone,
                    callback = function()
                        if isKnotPosition then
                            TP.OverrideKnotAssignment(mechName, positionNumber, candidateName, true)
                        elseif isHoFPosition then
                            TP.OverrideHoFAssignment(positionNumber, candidateName, true)
                        else
                            TP.OverrideAssignment(currentZoneId, mechName, positionNumber, candidateName, true, true)
                        end
                    end,
                })
            end
            self:ShowPlayerAssignmentDropdown(control,
                "Assign [" .. requiredRoleLabel .. " slot]", entries)
        end
        return
    end
    if button == MOUSE_BUTTON_INDEX_RIGHT then
        showPlayerContextMenu(playerName, currentZoneId, mechName, positionNumber, control, positionName)
    elseif button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= myName then
        local unitTag = TP.GetUnitTagByName(playerName)
        if unitTag then
            TP.StartWhisperAssignment(playerName, positionName)
        else
            TP.NotifyWarning("TP-GROUP-002")
        end
    end
end

local function onSlotMouseEnter(control)
    local row = control.tpBinding
    if not row.entry then return end
    local self, dragContextKey, positionNumber = row.self, row.dragContextKey, row.positionNumber
    local p, baseColor = row.p, row.baseColor
    local isDropTarget = self:TrackAssignmentDragTarget(control, dragContextKey,
        positionNumber, p, baseColor)
    if not isDropTarget then control:SetColor(unpack(p.hoverText)) end
end

local function onSlotMouseExit(control)
    local row = control.tpBinding
    if not row.entry then return end
    local self, baseColor = row.self, row.baseColor
    self:ClearAssignmentDragTarget(control, baseColor)
    control:SetColor(unpack(baseColor))
end

local function onMechanicMouseEnter(selfBtn)
    local row = selfBtn.tpBinding
    local p = row.p
    selfBtn.label:SetColor(unpack(p.hoverText))
    selfBtn.rowBg:SetCenterColor(unpack(p.hoverRow))
    selfBtn.rowBg:SetEdgeColor(unpack(p.hoverEdge))
end

local function onMechanicMouseExit(selfBtn)
    local row = selfBtn.tpBinding
    local p = row.p
    if TP.lastMechanicShown == selfBtn.mechName then
        selfBtn.label:SetColor(unpack(p.activeText))
        selfBtn.rowBg:SetCenterColor(unpack(p.activeRow))
        selfBtn.rowBg:SetEdgeColor(unpack(p.activeEdge))
    else
        selfBtn.label:SetColor(unpack(p.text))
        selfBtn.rowBg:SetCenterColor(unpack(p.row))
        selfBtn.rowBg:SetEdgeColor(unpack(p.rowEdge))
    end
end

local function onMechanicMouseUp(control, button, upInside)
    local row = control.tpBinding
    local self, currentZoneId = row.self, row.currentZoneId
    if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
    local selectedMechanic = control.mechName
    if not selectedMechanic then return end

    if TP.lastMechanicShown == selectedMechanic then

        self.assignmentsManuallyCollapsed = true
        TP.lastMechanicShown = nil
        TP.InvalidateGroupSnapshot()
        self:PopulateMechanicList()
        return
    end

    self.assignmentsManuallyCollapsed = false
    TP.AssignSpecificMechanic(currentZoneId, selectedMechanic, self:ShowsSendButton())
end

local function onClearMouseEnter(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
end

local function onClearMouseExit(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
end

local function onClearMouseDown(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearPressedText))
end

local function onClearMouseUp(control)
    local row = control.tpBinding
    local p, clearAssignmentsLabel = row.p, row.clearAssignmentsLabel
    clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
end

local function onClearClicked(control)
    local row = control.tpBinding
    local self = row.self
    PlaySound(SOUNDS.DIALOG_ACCEPT)

    TP.ClearAllPlayerAssignments()
    self.assignmentsManuallyCollapsed = false
    self.customLastMechanicId = nil
    self.nonTrialsLastMechanicId = nil

    TP.UI:PopulateMechanicList()
    TP.ClearChatEntry()
end

function UI:BuildTrialRows()
    local currentZoneId = self:GetSelectedZoneId()
    local isNonTrialsSelected = TP.NON_TRIALS_KEY ~= nil
        and self.myAssignmentsTrialKey == TP.NON_TRIALS_KEY
    local trialData = isNonTrialsSelected and true or TP.GetTrialData(currentZoneId)
    if not trialData then
        self:UpdatePanelMouseInteractionForUIMode()
        return
    end
    local zoneName = isNonTrialsSelected and (TP.NON_TRIALS_LABEL or "Non-Trials")
        or TP.GetTrialDisplayName(currentZoneId)
    local wm = WINDOW_MANAGER
    local p = self:GetPalette()
    local offsetY = 0

    offsetY = offsetY + 10

    local vetLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInSectionHeading")
    TP.SetListFont(vetLabel, getThemedFont("MEDIUM_FONT", 14))
    vetLabel:SetText("ASSIGNMENTS")
    vetLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    vetLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
    vetLabel:SetColor(unpack(p.section))
    table.insert(self.buttons, vetLabel)
    offsetY = offsetY + 21

    local clearAssignmentsButton = self:AcquireListControl(self.container, CT_BUTTON, "builtInClearButton")
    clearAssignmentsButton:SetDimensions(66, 22)
    clearAssignmentsButton:SetAnchor(TOPRIGHT, self.container, TOPRIGHT, -4, offsetY - 18)
    clearAssignmentsButton:SetClickSound("Click")

    local clearAssignmentsLabel = clearAssignmentsButton.tpClearLabel
    if not clearAssignmentsLabel then
        clearAssignmentsLabel = wm:CreateControl(nil, clearAssignmentsButton, CT_LABEL)
        clearAssignmentsButton.tpClearLabel = clearAssignmentsLabel
    end
    TP.SetListFont(clearAssignmentsLabel, getThemedFont("MEDIUM_FONT", 12))
    clearAssignmentsLabel:SetText("clear all")
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
    clearAssignmentsLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    if clearAssignmentsLabel.ClearAnchors then clearAssignmentsLabel:ClearAnchors() end
    clearAssignmentsLabel:SetAnchorFill(clearAssignmentsButton)

    clearAssignmentsButton:SetEnabled(true)
    clearAssignmentsButton:SetMouseEnabled(true)
    clearAssignmentsButton:SetAlpha(1)
    clearAssignmentsButton.tpDisabled = false
    local binding = clearAssignmentsButton.tpBinding
    if not binding then
        binding = {}
        clearAssignmentsButton.tpBinding = binding
        clearAssignmentsButton:SetHandler("OnMouseEnter", onClearMouseEnter)
        clearAssignmentsButton:SetHandler("OnMouseExit", onClearMouseExit)
        clearAssignmentsButton:SetHandler("OnMouseDown", onClearMouseDown)
        clearAssignmentsButton:SetHandler("OnMouseUp", onClearMouseUp)
        clearAssignmentsButton:SetHandler("OnClicked", onClearClicked)
    end
    binding.p = p
    binding.clearAssignmentsLabel = clearAssignmentsLabel
    binding.self = self

    table.insert(self.buttons, clearAssignmentsButton)

    local mechOrder = isNonTrialsSelected and {} or (TP.GetMechanicOrder(currentZoneId) or {})
    local savedZone = not isNonTrialsSelected
        and ((TP.savedAssignments and TP.savedAssignments[currentZoneId]) or {}) or {}

    for index, mechName in ipairs(mechOrder) do
        local mechanicDefinition = TP.GetMechanicDefinition(currentZoneId, mechName)
        local mechanicDisplayName = mechanicDefinition and mechanicDefinition.displayName or mechName
        local btn = self:AcquireListControl(self.container, CT_BUTTON, "builtInMechanicRow")
        btn.tpLayoutHeight = 31
        btn.tpPanelWidthMode = "full"
        btn:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
        btn.mechName = mechName
        btn.tpScrollAnchorKey = "builtin-row:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
        btn.tpScrollAnchorY = offsetY
        btn.tpScrollAnchorHeight = 31
        btn:SetMouseEnabled(true)
        btn:SetClickSound("Click")

        local rowBg = btn.rowBg
        if not rowBg then
            rowBg = wm:CreateControl(nil, btn, CT_BACKDROP)
            rowBg:SetAnchorFill(btn)
            btn.rowBg = rowBg
        end
        rowBg:SetCenterColor(unpack(p.row))
        rowBg:SetEdgeColor(unpack(p.rowEdge))
        rowBg:SetEdgeTexture(nil, 1, 1, 1)
        rowBg:SetDrawLevel(1)
        local activeMark = btn.activeMark
        if not activeMark then
            activeMark = wm:CreateControl(nil, btn, CT_BACKDROP)
            btn.activeMark = activeMark
            activeMark:SetDimensions(3, 20)
            activeMark:SetAnchor(LEFT, btn, LEFT, 1, 0)
        end
        activeMark:SetCenterColor(unpack(p.activeMark))
        activeMark:SetEdgeColor(unpack(p.activeMark))
        activeMark:SetDrawLevel(2)

        local label = btn.label
        if not label then
            label = wm:CreateControl(nil, btn, CT_LABEL)
            btn.label = label
        end
        local isActive = TP.lastMechanicShown == mechName
        TP.SetListFont(label, getThemedFont("BOLD_FONT", 15))
        if label.ClearAnchors then label:ClearAnchors() end
        label:SetAnchor(TOPLEFT, btn, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, isActive and self:AssignmentTitleRightInset() or -6, 0)
        if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetDrawLevel(3)
        label:SetText("•  " .. mechanicDisplayName)

        activeMark:SetHidden(not isActive)
        if isActive then
            label:SetColor(unpack(p.activeText))
            rowBg:SetCenterColor(unpack(p.activeRow))
            rowBg:SetEdgeColor(unpack(p.activeEdge))
            self:ShowAssignmentShuffleAction(btn, function(mouseButton)

                local shuffled = TP.SmartShuffleMechanic(
                    currentZoneId, mechName, mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT)
                if shuffled and not self:ShowsSendButton() then
                    TP.PrintCurrentAssignments(currentZoneId, mechName)
                end
            end, p)
            self:ShowAssignmentChatAction(btn, function()
                TP.PrintCurrentAssignments(currentZoneId, mechName)
            end, p)
        else
            label:SetColor(unpack(p.text))
        end

        local binding = btn.tpBinding
        if not binding then
            binding = {}
            btn.tpBinding = binding
            btn:SetHandler("OnMouseEnter", onMechanicMouseEnter)
            btn:SetHandler("OnMouseExit", onMechanicMouseExit)
            btn:SetHandler("OnMouseUp", onMechanicMouseUp)
        end
        binding.p = p
        binding.self = self
        binding.currentZoneId = currentZoneId

        table.insert(self.buttons, btn)

        offsetY = offsetY + 38

        local mechanicEntries = savedZone[mechName]
        if self:ShouldExpandMechanic(mechName, savedZone) then
            local myName = zo_strformat("<<1>>", GetUnitDisplayName("player"))
            for i, entry in ipairs(mechanicEntries or {}) do
                local playerName = entry.name
                local pos = entry.position
                local positionNumber = i
                local positionName = pos

                local requiredRole = TP.GetRequiredRoleForPosition(currentZoneId, mechName, i)
                local requiredRoleLabel = requiredRole and TP.GetRoleLabelForRoleId(requiredRole) or "DD"
                local playerLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInAssignmentLabel")
                playerLabel.tpScrollAnchorKey = "builtin-position:" .. tostring(currentZoneId)
                    .. ":" .. tostring(mechName) .. ":" .. tostring(positionNumber)
                playerLabel.tpScrollAnchorY = offsetY
                playerLabel.tpScrollAnchorHeight = 23
                local assignmentRowHeight = 23
                local font = getThemedFont("MEDIUM_FONT", 14)
                playerLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                playerLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 25, offsetY)

                local desiredWidth, baseColor = self:UpdateAssignmentLabel(playerLabel, entry,
                    playerName, pos, requiredRoleLabel, p, font, assignmentRowHeight, true, true)
                self:RegisterAdaptiveAssignmentLabel(playerLabel, desiredWidth, assignmentRowHeight)

                playerLabel:SetMouseEnabled(true)
                local dragContextKey = "builtin:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
                local binding = playerLabel.tpBinding
                if not binding then
                    binding = {}
                    playerLabel.tpBinding = binding
                    playerLabel:SetHandler("OnMouseDown", onSlotMouseDown)
                    playerLabel:SetHandler("OnMouseUp", onSlotMouseUp)
                    playerLabel:SetHandler("OnMouseEnter", onSlotMouseEnter)
                    playerLabel:SetHandler("OnMouseExit", onSlotMouseExit)
                end
                binding.self = self
                binding.dragContextKey = dragContextKey
                binding.currentZoneId = currentZoneId
                binding.mechName = mechName
                binding.positionNumber = positionNumber
                binding.playerName = playerName
                binding.entry = entry
                binding.positionName = positionName
                binding.myName = myName
                binding.p = p
                binding.baseColor = baseColor

                table.insert(self.buttons, playerLabel)
                offsetY = offsetY + 23
            end
            offsetY = offsetY + 5

        end

    end

    local sepBottom = self:AcquireListControl(self.window, CT_TEXTURE, "builtInFooterDivider")
    sepBottom:SetColor(unpack(p.zoneText))
    sepBottom:SetDrawLevel(2)
    sepBottom:SetMouseEnabled(false)
    sepBottom:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -31)
    self.footerDivider = sepBottom
    table.insert(self.buttons, sepBottom)

    local trialSelector = self:AcquireListControl(self.window, CT_BUTTON, "builtInTrialSelector")
    trialSelector:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -5)
    self.trialSelector = trialSelector
    trialSelector:SetDrawLevel(1)
    trialSelector:SetMouseEnabled(true)
    trialSelector:SetClickSound("Click")

    local trialLabel = trialSelector.tpTrialLabel
    if not trialLabel then
        trialLabel = wm:CreateControl(nil, trialSelector, CT_LABEL)
        trialSelector.tpTrialLabel = trialLabel
    end

    if trialLabel.ClearAnchors then trialLabel:ClearAnchors() end
    TP.SetListFont(trialLabel, getThemedFont("BOLD_FONT", 14))

    trialLabel:SetText(zoneName .. "   v")
    trialLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetAnchorFill(trialSelector)
    trialLabel:SetColor(unpack(p.zoneText))
    trialLabel:SetDrawLevel(3)

    self.trialSelector = trialSelector
    self.trialLabel = trialLabel
    self.trialArrow = nil

    local binding = trialSelector.tpBinding
    if not binding then
        binding = {}
        trialSelector.tpBinding = binding
        trialSelector:SetHandler("OnMouseEnter", onSelectorMouseEnter)
        trialSelector:SetHandler("OnMouseExit", onSelectorMouseExit)
        trialSelector:SetHandler("OnMouseUp", onSelectorMouseUp)
    end
    binding.p = p
    binding.trialLabel = trialLabel
    binding.self = self
    binding.trialSelector = trialSelector
    table.insert(self.buttons, trialSelector)

    self.contentHeight = offsetY + 40
end

function UI:ShouldShow()
    if not self.panelEnabled then return false end
    return self:GetSelectedZoneId() ~= nil
end

function UI:RegisterFragment()
    if self.fragment or not self.window then return end
    local fragment = ZO_HUDFadeSceneFragment:New(self.window, nil, 0)
    fragment:SetConditional(function() return self:ShouldShow() end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.fragment = fragment
end

function UI:EnsureShown()
    if self.panelEnabled and self.window and not self.window:IsHidden() then
        self:UpdatePanelMouseInteractionForUIMode()
        return true
    end
    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        return false
    end
    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()

    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
    return true
end

function UI:Toggle()
    if self.panelEnabled then
        local wasShown = self.window and not self.window:IsHidden()
        self:HideTrialDropdown()
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        end
        self.panelEnabled = false
        self:ClearButtons()
        if self.window then self.window:SetHidden(true) end

        if wasShown then SCENE_MANAGER:SetInUIMode(false) end
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return
    end

    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        TP.NotifyWarning(nil, "TrialPositions could not open a trial assignment because you are not currently in a supported trial. Enter a supported trial and try again.")
        return
    end

    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()

    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
end
