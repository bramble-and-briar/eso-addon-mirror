-- TrialPositions_UI.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.UI = TP.UI or {}
local UI = TP.UI

-- TrialPositions uses a fixed 100% interface scale. Keep these compatibility
-- methods because other modules register menus through them, but do not expose
-- or apply per-user scaling.
-- Keep the native ZO_ScrollContainer scrolling implementation intact.
-- TrialPositions only suppresses the template's visual decorations. Avoid
-- recursively walking the control tree or hooking private UpdateScroll* methods:
-- those implementation details can change between ESO patches.
local function hideScrollDecoration(control)
    if not control then return end
    if control.SetMouseEnabled then control:SetMouseEnabled(false) end
    if control.SetAlpha then control:SetAlpha(0) end
    if control.SetHidden then control:SetHidden(true) end
end

local function hookScrollDecorationShow(control)
    if not control or control.tpScrollDecorationShowHooked then return end

    -- OnShow is attached only to the known decoration children, not to the
    -- scroll viewport or its scrolling content. Post-hooking preserves any
    -- handler already installed by ESO's template. ZO_PostHookHandler is a
    -- global ESO helper in the supported client API, so call it directly.
    ZO_PostHookHandler(control, "OnShow", function(shownControl)
        hideScrollDecoration(shownControl)
    end)
    control.tpScrollDecorationShowHooked = true
end

function UI:HideScrollDecorationsFor(viewport, scrollArea)
    if not viewport then return end

    -- These are the conventional named decoration children of
    -- ZO_ScrollContainer. Do not recurse into user content: a custom control
    -- may legitimately contain a child whose name includes "Scroll".
    local candidates = {
        "ScrollBar", "Scrollbar", "ScrollBarContainer",
        "ScrollUpButton", "ScrollDownButton",
        "ScrollBarUpButton", "ScrollBarDownButton",
        "ScrollIndicator", "ScrollIndicatorTop", "ScrollIndicatorBottom",
        "ScrollUpIndicator", "ScrollDownIndicator",
        "ScrollKeyUp", "ScrollKeyDown",
    }

    local function hideNamedChildren(parent)
        if not parent or type(parent.GetNamedChild) ~= "function" then return end
        for _, childName in ipairs(candidates) do
            local child = parent:GetNamedChild(childName)
            if child then
                hookScrollDecorationShow(child)
                hideScrollDecoration(child)
            end
        end
    end

    hideNamedChildren(viewport)
    scrollArea = scrollArea or (viewport.GetNamedChild and viewport:GetNamedChild("Scroll"))
    hideNamedChildren(scrollArea)
end

function UI:HideScrollDecorations()
    self:HideScrollDecorationsFor(self.scrollViewport, self.scrollArea)
end

function UI:InstallHiddenScrollbarHooksFor(viewport, scrollArea)
    if not viewport then return end
    -- Intentionally do not hook UpdateScrollBar/UpdateScrollIndicator or read
    -- private viewport fields. The native scroll subsystem remains enabled;
    -- known visual children are hidden after initialization and when shown.
    self:HideScrollDecorationsFor(viewport, scrollArea)
end

function UI:InstallHiddenScrollbarHooks()
    self:InstallHiddenScrollbarHooksFor(self.scrollViewport, self.scrollArea)
end

function UI:ExpandScrollArea(viewport, scrollArea)
    if not viewport or not scrollArea then return false end
    if scrollArea.ClearAnchors then scrollArea:ClearAnchors() end
    if scrollArea.SetAnchorFill then
        scrollArea:SetAnchorFill(viewport)
    elseif scrollArea.SetAnchor then
        scrollArea:SetAnchor(TOPLEFT, viewport, TOPLEFT, 0, 0)
        scrollArea:SetAnchor(BOTTOMRIGHT, viewport, BOTTOMRIGHT, 0, 0)
    else
        return false
    end
    self:HideScrollDecorationsFor(viewport, scrollArea)
    return true
end

local function getNamedChildSafe(parent, name)
    if not parent or type(parent.GetNamedChild) ~= "function" then return nil end
    return parent:GetNamedChild(name)
end

function UI:GetMainScalePercent()
    return 100
end

function UI:GetMenuScalePercent()
    return 100
end

function UI:RegisterScalableMenu(control)
    if not control then return end
    if control.SetScale then control:SetScale(1) end
    if control.SetClampedToScreen then control:SetClampedToScreen(true) end
end

function UI:ApplyScale()
    -- Compatibility entry point for existing module calls. Scaling is fixed at
    -- 100%; no SavedVariables or settings control can alter the UI dimensions.
    if self.window and self.window.SetScale then
        self.window:SetScale(1)
        if self.window.SetClampedToScreen then self.window:SetClampedToScreen(true) end
    end
end


-- Assignment rows can request a wider panel. The window grows only as much as
-- needed and never exceeds 2x its normal width. All row labels then share the
-- resulting content width so the list remains visually aligned. The exact
-- scroll-child height is tracked separately from ESO's ScrollChild dimensions.
function UI:BeginAdaptiveWidthLayout()
    self.assignmentRowLabels = {}
    self.assignmentRequiredLabelWidth = 232
    self.contentHeight = 0
end

function UI:RegisterAdaptiveAssignmentLabel(label, desiredWidth, height)
    if not label then return end
    self.assignmentRowLabels = self.assignmentRowLabels or {}
    table.insert(self.assignmentRowLabels, { control = label, height = height or 21 })
    desiredWidth = tonumber(desiredWidth) or 232
    self.assignmentRequiredLabelWidth = math.max(self.assignmentRequiredLabelWidth or 232, desiredWidth)
end

function UI:ApplyAdaptivePanelWidth()
    if not self.window or not self.container then return end

    local requiredLabelWidth = tonumber(self.assignmentRequiredLabelWidth) or 232
    local panelWidth, contentWidth, rowLabelWidth = TP.GetAdaptivePanelDimensions(requiredLabelWidth)

    local mainScale = self:GetMainScalePercent() / 100
    local rootWidth = GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    local rootHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 1080
    if type(rootWidth) ~= "number" or rootWidth <= 0 then rootWidth = 1920 end
    if type(rootHeight) ~= "number" or rootHeight <= 0 then rootHeight = 1080 end

    -- Preserve the existing adaptive width while allowing the scroll region to
    -- use its entire inner width. ZO_ScrollContainer reserves a scrollbar gutter
    -- by default; the internal Scroll area below is expanded to fill that space
    -- because its visual scrollbar is hidden.
    local maxPanelWidth = math.max(280, (rootWidth - 24) / mainScale)
    panelWidth = math.min(panelWidth, maxPanelWidth)
    contentWidth = panelWidth - 20
    rowLabelWidth = math.max(180, contentWidth - 28)
    self.adaptivePanelWidth = panelWidth

    -- Use the content height from the list builder, never ScrollChild:GetHeight():
    -- ESO may report the viewport height instead of the full scroll extent.
    local contentHeight = tonumber(self.contentHeight)
    if not contentHeight or contentHeight <= 0 then
        contentHeight = self.container:GetHeight()
    end
    contentHeight = math.max(0, contentHeight or 0)

    -- Natural growth is allowed up to twice the normal 260-unit panel height.
    -- The footer and header reserve 100 units, so a 420-unit content list fits
    -- exactly at the 520-unit cap. Only content beyond that needs scrolling.
    local normalPanelHeight = 260
    local preferredMaxPanelHeight = normalPanelHeight * 2 -- 520 = 200%
    local requestedPanelHeight = math.max(normalPanelHeight, contentHeight + 100)
    local availableScreenHeight = math.max(180, rootHeight - 24)
    local screenMaxPanelHeight = availableScreenHeight / mainScale
    local maxPanelHeight = math.min(preferredMaxPanelHeight, screenMaxPanelHeight)
    maxPanelHeight = math.max(160, maxPanelHeight)
    local panelHeight = math.min(requestedPanelHeight, maxPanelHeight)

    self.window:SetDimensions(panelWidth, panelHeight)
    if self.window.SetClampedToScreen then
        self.window:SetClampedToScreen(true)
    end
    if self.headerBg then self.headerBg:SetDimensions(panelWidth, 38) end
    if self.titleDragHandle then self.titleDragHandle:SetDimensions(panelWidth, 38) end

    if self.scrollViewport then
        -- Tabs/header occupy 66 units and footer controls reserve 34 units.
        -- The viewport fills the available panel width. Its internal Scroll
        -- control is also stretched to the full viewport because the scrollbar
        -- decorations are hidden; this prevents mechanic bars being clipped.
        local viewportHeight = math.max(60, panelHeight - 100)
        self.scrollViewport:SetDimensions(contentWidth, viewportHeight)

        local scrollArea = self.scrollArea or getNamedChildSafe(self.scrollViewport, "Scroll")
        if scrollArea then
            self.scrollArea = scrollArea
            if scrollArea.ClearAnchors then scrollArea:ClearAnchors() end
            if scrollArea.SetAnchorFill then
                scrollArea:SetAnchorFill(self.scrollViewport)
            elseif scrollArea.SetAnchor then
                scrollArea:SetAnchor(TOPLEFT, self.scrollViewport, TOPLEFT, 0, 0)
                scrollArea:SetAnchor(BOTTOMRIGHT, self.scrollViewport, BOTTOMRIGHT, 0, 0)
            end
        end

        -- Keep ScrollChild parented to the actual scroll area. Its previous
        -- anchor to the outer container bypassed the template's inner viewport
        -- and was the source of cropped right edges on some UI scales.
        local scrollChildParent = scrollArea or self.scrollViewport
        if self.container.GetParent and self.container.SetParent then
            local currentParent = self.container:GetParent()
            if currentParent ~= scrollChildParent then
                self.container:SetParent(scrollChildParent)
            end
        end
        if self.container.ClearAnchors then self.container:ClearAnchors() end
        self.container:SetAnchor(TOPLEFT, scrollChildParent, TOPLEFT, 0, 0)
        self.container:SetDimensions(contentWidth, contentHeight)

        -- Re-hide known visual decorations after layout changes. The native
        -- scroll control itself remains untouched.
        self:HideScrollDecorations()
    else
        self.container:SetDimensions(contentWidth, contentHeight)
    end

    for _, control in ipairs(self.buttons or {}) do
        if control and control.tpPanelWidthMode then
            local height = type(control.GetHeight) == "function" and control:GetHeight() or 0
            if height > 0 then
                if control.tpPanelWidthMode == "full" or control.tpPanelWidthMode == "divider" then
                    control:SetDimensions(contentWidth, height)
                elseif control.tpPanelWidthMode == "innerLabel" then
                    control:SetDimensions(math.max(160, contentWidth - 16), height)
                elseif control.tpPanelWidthMode == "customCreatePrimary"
                    or control.tpPanelWidthMode == "customCreateSecondary" then
                    local actionGap = 6
                    local availableWidth = math.max(1, contentWidth - actionGap)
                    local primaryWidth = math.floor(availableWidth * 2 / 3)
                    local secondaryWidth = availableWidth - primaryWidth
                    local isPrimary = control.tpPanelWidthMode == "customCreatePrimary"
                    local x = isPrimary and 0 or (primaryWidth + actionGap)
                    local width = isPrimary and primaryWidth or secondaryWidth
                    control:ClearAnchors()
                    control:SetAnchor(TOPLEFT, self.container, TOPLEFT, x,
                        tonumber(control.tpPanelRowY) or 0)
                    control:SetDimensions(width, height)
                elseif control.tpPanelWidthMode == "customCreateAction" then
                    local actionGap = 4
                    local actionIndex = math.max(0, math.min(2,
                        math.floor(tonumber(control.tpPanelActionIndex) or 0)))
                    local availableWidth = math.max(1, contentWidth - (actionGap * 2))
                    local actionWidth = math.floor(availableWidth / 3)
                    local x = actionIndex * (actionWidth + actionGap)
                    local width = actionIndex == 2 and (contentWidth - x) or actionWidth
                    control:ClearAnchors()
                    control:SetAnchor(TOPLEFT, self.container, TOPLEFT, x,
                        tonumber(control.tpPanelRowY) or 0)
                    control:SetDimensions(width, height)
                end
            end
        end
    end

    for _, item in ipairs(self.assignmentRowLabels or {}) do
        local control = item.control
        if control and control.SetDimensions then
            control:SetDimensions(rowLabelWidth, item.height)
        end
    end

    if self.footerDivider then
        local dividerWidth = math.floor(math.min(142, math.max(112, contentWidth * 0.52)) + 0.5)
        self.footerDivider:SetDimensions(dividerWidth, 1)
    end
    if self.trialSelector then
        self.trialSelector:SetDimensions(math.max(236, contentWidth - 24), 24)
    end

    -- Keep the familiar 2:1 tab ratio and existing margins at every panel width.
    for _, button in ipairs(self.customTabButtons or {}) do
        local tabGap, tabLeft = 6, 10
        local available = contentWidth - tabGap
        local leftWidth = math.floor(available * 2 / 3)
        local rightWidth = available - leftWidth
        local width = button.tab == "builtIn" and leftWidth or rightWidth
        local x = button.tab == "builtIn" and tabLeft or (tabLeft + leftWidth + tabGap)
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, self.window, TOPLEFT, x, 40)
        button:SetDimensions(width, 24)
    end

    -- Keep ESO's scrollbar thumb and the scroll child's real offset in sync
    -- after rows are added, removed, or expanded. Setting the child's height
    -- alone can otherwise leave the scrollbar using stale extents until the
    -- next mouse-wheel event.
    if self.scrollViewport then
        ZO_Scroll_UpdateScrollBar(self.scrollViewport, true)
    end
end

-- Preserve visible list content through semantic row anchors when a list is
-- rebuilt. Both views use the same capture/restore logic, but keep independent
-- in-session state because they share one native ESO scroll container.
-- Shared semantic-anchor scrolling for every long list that uses an ESO
-- ZO_ScrollContainer. Callers provide their own viewport, scroll area and rows.
function UI:CaptureSemanticScrollState(scrollArea, controls)
    if not scrollArea then return {offset = 0, anchors = {}} end

    local _, currentOffset = scrollArea:GetScrollOffsets()
    currentOffset = math.max(0, tonumber(currentOffset) or 0)

    local anchors, partiallyVisibleAnchor = {}, nil
    for _, control in ipairs(controls or {}) do
        local key = control and control.tpScrollAnchorKey
        local rowY = control and tonumber(control.tpScrollAnchorY)
        local rowHeight = control and tonumber(control.tpScrollAnchorHeight) or 0
        if key and rowY then
            local anchor = {key = key, screenDelta = rowY - currentOffset}
            if rowY >= currentOffset then
                table.insert(anchors, anchor)
            elseif rowY + rowHeight > currentOffset and not partiallyVisibleAnchor then
                partiallyVisibleAnchor = anchor
            end
        end
    end

    table.sort(anchors, function(left, right)
        return left.screenDelta < right.screenDelta
    end)
    if #anchors == 0 and partiallyVisibleAnchor then anchors[1] = partiallyVisibleAnchor end
    return {offset = currentOffset, anchors = anchors}
end

function UI:RestoreSemanticScrollState(scrollViewport, scrollArea, controls, scrollState)
    local targetOffset = type(scrollState) == "table"
        and tonumber(scrollState.offset) or tonumber(scrollState)
    targetOffset = math.max(0, targetOffset or 0)

    local positionsByKey = {}
    for _, control in ipairs(controls or {}) do
        local key = control and control.tpScrollAnchorKey
        local rowY = control and tonumber(control.tpScrollAnchorY)
        if key and rowY and positionsByKey[key] == nil then
            positionsByKey[key] = rowY
        end
    end

    local anchors = type(scrollState) == "table" and scrollState.anchors or nil
    if type(anchors) == "table" then
        for _, anchor in ipairs(anchors) do
            local newY = anchor and positionsByKey[anchor.key]
            local screenDelta = anchor and tonumber(anchor.screenDelta)
            if newY and screenDelta then
                targetOffset = math.max(0, newY - screenDelta)
                break
            end
        end
    end

    if scrollViewport then
        ZO_Scroll_UpdateScrollBar(scrollViewport, true)
    end
    if scrollArea and type(scrollArea.GetScrollExtents) == "function" then
        local _, maximumOffset = scrollArea:GetScrollExtents()
        if type(maximumOffset) == "number" then
            targetOffset = math.min(targetOffset, math.max(0, maximumOffset))
        end
    end

    if scrollViewport then
        if targetOffset > 0 then
            ZO_Scroll_ScrollAbsoluteInstantly(scrollViewport, targetOffset)
        else
            ZO_Scroll_ResetToTop(scrollViewport)
        end
    elseif scrollArea and type(scrollArea.SetVerticalScroll) == "function" then
        scrollArea:SetVerticalScroll(targetOffset)
    end
end

local function captureListScrollState(self)
    return self:CaptureSemanticScrollState(self.scrollArea, self.buttons or {})
end

local function restoreListScrollState(self, scrollState)
    self:RestoreSemanticScrollState(self.scrollViewport, self.scrollArea, self.buttons or {}, scrollState)
end

-- MY ASSIGNMENTS needs semantic anchors because expanding/collapsing or
-- assigning a mechanic rebuilds rows with different heights. State is
-- session-only and is never written to SavedVariables.
function UI:SaveMyAssignmentsScrollPosition()
    local selectedZoneId = self:GetSelectedZoneId()
    if self.myAssignmentsScrollZoneId ~= selectedZoneId then
        self.myAssignmentsScrollZoneId = selectedZoneId
        self.myAssignmentsScrollOffset = 0
        self.myAssignmentsScrollAnchors = nil
    end

    local state = captureListScrollState(self)
    self.myAssignmentsScrollOffset = state.offset
    self.myAssignmentsScrollAnchors = state.anchors
end

function UI:BeginMyAssignmentsRefresh(selectedZoneId)
    -- A different trial always starts at the top; never carry an anchor or
    -- offset from the previous trial into the newly selected assignment list.
    if self.myAssignmentsScrollZoneId ~= selectedZoneId then
        self.myAssignmentsScrollZoneId = selectedZoneId
        self.myAssignmentsScrollOffset = 0
        self.myAssignmentsScrollAnchors = nil
    elseif self.lastRenderedListView == "myAssignments" then
        self:SaveMyAssignmentsScrollPosition()
    end

    return {
        offset = math.max(0, tonumber(self.myAssignmentsScrollOffset) or 0),
        anchors = self.myAssignmentsScrollAnchors,
    }
end

-- The two tabs share one native scroll control. Reset through ESO's scroll
-- container API so its scrollbar thumb and inner Scroll control both return
-- to the top before the next view is rendered.
function UI:ResetMainListScrollPosition()
    if self.scrollViewport then
        ZO_Scroll_ResetToTop(self.scrollViewport)
    end
    if self.scrollArea and self.scrollArea.SetVerticalScroll then
        self.scrollArea:SetVerticalScroll(0)
    end
    if self.scrollViewport then
        ZO_Scroll_UpdateScrollBar(self.scrollViewport, true)
    end
end

function UI:EndMyAssignmentsRefresh(scrollState)
    self.lastRenderedListView = "myAssignments"
    restoreListScrollState(self, scrollState)
end

-- Hide stale controls/state left by earlier versions before retiring the feature.
if UI.buttons then
    for _, control in ipairs(UI.buttons) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
end
if UI.freeLabels then
    for _, label in ipairs(UI.freeLabels) do
        if label and label.SetHidden then label:SetHidden(true) end
    end
end
UI.freeLabels = nil
UI.freeAssignmentsVisible = nil
UI.freeAssignmentsY = nil
UI.buttons = {}

-- Theme fonts are resolved centrally from the active palette.
local getThemedFont = TP.GetThemedFont

-- Discard the pending chat draft through ESO's TextEntry component. This
-- keeps focus, fade state and scene transitions in sync with the chat system.
local function clearFallbackChatControl(control)
    if not control then return false end

    if type(control.Clear) == "function" then
        control:Clear()
    elseif type(control.SetText) == "function" then
        control:SetText("")
    else
        return false
    end

    if type(control.LoseFocus) == "function" then
        control:LoseFocus()
    end
    return true
end

function TP.ClearChatEntry()
    local textEntry = CHAT_SYSTEM and CHAT_SYSTEM.textEntry

    -- The supported ESO TextEntry class always provides Close(false). Its
    -- implementation clears the draft and releases focus when the entry is open.
    if textEntry then
        textEntry:Close(false)
        return true
    end

    -- The standalone edit control is only a fallback for a not-yet-created
    -- chat system; optional control methods are checked on that live object.
    return clearFallbackChatControl(_G.ZO_ChatWindowTextEntryEditBox)
end

-- Open ESO's regular mail-compose scene with the add-on author prefilled.
-- This never sends a message; the player reviews and sends it manually.
function TP.OpenFeedbackMail()
    local recipient = "@AlexMoin"
    local versionInfo = TP.VERSION
    if type(versionInfo) ~= "table" or type(versionInfo.display) ~= "string"
        or type(versionInfo.channel) ~= "string" then
        TP.msg("Could not determine the TrialPositions version. Please send feedback to @AlexMoin.")
        return false
    end

    local feedbackSubject = string.format(
        "[TrialPositions %s — %s] Feedback", versionInfo.display, versionInfo.channel)
    -- Populate the compose form only once its scene is ready. Handle an already
    -- open mail scene directly; CallWhen alone would miss that state and could
    -- leave an older draft subject visible.
    local function prefillFeedbackDraft()
        local mailSend = MAIL_SEND
        if not mailSend then
            TP.msg("Could not open the mail form. Please send feedback to @AlexMoin.")
            return false
        end

        if type(mailSend.ClearFields) == "function" then
            mailSend:ClearFields()
        end

        if type(mailSend.SetReply) == "function" then
            mailSend:SetReply(recipient, "")
        elseif mailSend.to and type(mailSend.to.SetText) == "function" then
            mailSend.to:SetText(recipient)
        else
            TP.msg("Could not prefill the mail recipient. Please send feedback to @AlexMoin.")
            return false
        end

        if not mailSend.subject or type(mailSend.subject.SetText) ~= "function" then
            TP.msg("Could not prefill the feedback subject. Please send feedback to @AlexMoin.")
            return false
        end
        mailSend.subject:SetText(feedbackSubject)
        -- The feedback draft intentionally contains no prewritten body. ClearFields
        -- normally clears it; explicitly clear the edit control when available so
        -- a previously open draft cannot leave old text behind.
        if mailSend.body and type(mailSend.body.SetText) == "function" then
            mailSend.body:SetText("")
        end
        return true
    end

    local mailScene = SCENE_MANAGER:GetScene("mailSend")
    if mailScene:GetState() == SCENE_SHOWN then
        return prefillFeedbackDraft()
    end

    SCENE_MANAGER:CallWhen("mailSend", SCENE_SHOWN, prefillFeedbackDraft)
    MAIN_MENU_KEYBOARD:ShowScene("mailSend")
    return true
end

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

-- Shared candidate-label formatting keeps built-in and custom manual pickers
-- consistent, including role-mismatch warnings and dead-player indicators.
function UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
    return formatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
end

-- One player-context menu is shared by built-in and custom assignments. The
-- callers provide only mechanic-specific data operations; labels, ordering,
-- role hints, lock state presentation and menu styling stay identical.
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
                    TP.msg("Player not found in group.")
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
                    TP.msg(string.format("Whisper not sent: %s is not currently in your group.", playerName))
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

function UI:GetCustomThemeById(themeId)
    return TP.Themes:GetCustomThemeById(themeId)
end

function UI:GetBuiltInPalette(theme)
    return TP.Themes:GetBuiltInPalette(theme)
end

function UI:GetPalette()
    return TP.Themes:GetPalette()
end



-- Window opacity keeps the former palette transparency at the new default (90).
-- Values above 90 progressively raise the panel/popup surface alpha to 1.0;
-- 100 is therefore genuinely opaque. Values below 90 fade the complete UI root.
local DEFAULT_WINDOW_OPACITY = 90

function UI:GetWindowOpacityValue()
    local sv = TP.ThemeDraft or TP.SV
    local opacity = sv and tonumber(sv.windowOpacity) or DEFAULT_WINDOW_OPACITY
    return math.max(10, math.min(100, math.floor(opacity + 0.5)))
end

function UI:GetWindowRootAlpha()
    return math.min(1, self:GetWindowOpacityValue() / DEFAULT_WINDOW_OPACITY)
end

local function getOpacityAdjustedColor(color, opacity)
    local alpha = color[4] == nil and 1 or color[4]
    if opacity > DEFAULT_WINDOW_OPACITY then
        local amount = (opacity - DEFAULT_WINDOW_OPACITY) / (100 - DEFAULT_WINDOW_OPACITY)
        alpha = alpha + ((1 - alpha) * amount)
    end
    return color[1] or 1, color[2] or 1, color[3] or 1, alpha
end

function UI:SetBackdropPalette(backdrop, centerColor, edgeColor)
    if not backdrop then return end
    local opacity = self:GetWindowOpacityValue()
    if centerColor and backdrop.SetCenterColor then
        backdrop:SetCenterColor(getOpacityAdjustedColor(centerColor, opacity))
    end
    if edgeColor and backdrop.SetEdgeColor then
        backdrop:SetEdgeColor(getOpacityAdjustedColor(edgeColor, opacity))
    end
end

function UI:ApplyAuxiliaryWindowOpacity(window)
    if not window then return end
    window:SetAlpha(self:GetWindowRootAlpha())
    local palette = self:GetPalette()
    if window.bg then
        self:SetBackdropPalette(window.bg, palette.background, palette.backgroundEdge)
    end
    if window.header then
        self:SetBackdropPalette(window.header, palette.header, palette.headerEdge)
    end
end


-- All add-on-owned menus use this renderer instead of ESO's fixed black
-- ClearMenu/AddMenuItem/ShowMenu popup. Keeping one renderer ensures context
-- menus, role selectors, export lists and player actions follow the active theme.
local THEMED_MENU_WIDTH = 250
local THEMED_MENU_ROW_HEIGHT = 28
local THEMED_MENU_HEADER_HEIGHT = 24
local THEMED_MENU_SEPARATOR_HEIGHT = 8
local THEMED_MENU_PADDING = 5

function UI:HideThemedMenu()
    self.themedMenuOpen = false
    self.themedMenuAnchor = nil
    self.themedMenuParent = nil
    if self.themedMenu then self.themedMenu:SetHidden(true) end
end

function UI:HideThemedMenuForParent(parentWindow)
    if parentWindow and self.themedMenuParent == parentWindow then
        self:HideThemedMenu()
    end
end

local function getThemedMenuText(label, entry)
    local text = tostring(label or "")
    local tone = entry and entry.tone
    if not tone then
        if string.find(text, "|cFF5555", 1, true) then tone = "danger"
        elseif string.find(text, "(locked)", 1, true) then tone = "success"
        elseif string.find(text, "|cFFFF88", 1, true) then tone = "warning"
        elseif string.find(text, "|cAAAAAA", 1, true) then tone = "muted" end
    end
    text = text:gsub("|c%x%x%x%x%x%x", ""):gsub("|r", "")
    return text, tone
end

local function getThemedMenuToneColor(palette, tone)
    if tone == "danger" then return palette.clearText or palette.missingText or palette.text end
    if tone == "success" then return palette.activeText or palette.text end
    if tone == "warning" then return palette.hoverText or palette.text end
    if tone == "muted" then return palette.playerText or palette.section or palette.text end
    return palette.text
end

local function ensureThemedMenuRow(self, index)
    local row = self.themedMenuRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    row = {}
    row.button = wm:CreateControl(nil, self.themedMenu, CT_BUTTON)
    row.button:SetMouseEnabled(true)

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(TOPLEFT, row.button, TOPLEFT, 8, 0)
    row.label:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -6, 0)
    row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetMouseEnabled(false)

    row.divider = wm:CreateControl(nil, row.button, CT_TEXTURE)
    row.divider:SetDimensions(1, 1)
    row.divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    row.divider:SetAnchor(TOPLEFT, row.button, TOPLEFT, 5, 3)
    row.divider:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -5, -3)
    row.divider:SetMouseEnabled(false)
    row.divider:SetHidden(true)

    row.button:SetHandler("OnMouseEnter", function(control)
        local entry = control.entry
        if not entry or entry.disabled or entry.separator then return end
        local palette = control.palette or UI:GetPalette()
        control.rowBg:SetCenterColor(unpack(palette.hoverRow))
        control.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
        control.rowLabel:SetColor(unpack(palette.hoverText))
    end)
    row.button:SetHandler("OnMouseExit", function(control)
        local entry = control.entry
        if not entry or entry.separator then return end
        local palette = control.palette or UI:GetPalette()
        if entry.selected then
            control.rowBg:SetCenterColor(unpack(palette.activeRow))
            control.rowBg:SetEdgeColor(unpack(palette.activeEdge))
            control.rowLabel:SetColor(unpack(palette.activeText))
        else
            control.rowBg:SetCenterColor(unpack(palette.row))
            control.rowBg:SetEdgeColor(unpack(palette.rowEdge))
            control.rowLabel:SetColor(unpack(entry.textColor or palette.text))
        end
    end)
    row.button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        local entry = control.entry
        if not entry or entry.disabled or entry.separator or not entry.callback then return end
        UI:HideThemedMenu()
        entry.callback()
    end)

    row.button.rowBg = row.bg
    row.button.rowLabel = row.label
    self.themedMenuRows[index] = row
    return row
end

local function ensureThemedMenu(self)
    if self.themedMenu then
        self.themedMenuRows = self.themedMenuRows or {}
        return self.themedMenu
    end

    local menu = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsThemedContextMenu")
    menu:SetDimensions(THEMED_MENU_WIDTH, 50)
    menu:SetHidden(true)
    menu:SetMovable(false)
    menu:SetMouseEnabled(true)
    menu:SetClampedToScreen(true)
    if menu.SetDrawTier and DT_MEDIUM then menu:SetDrawTier(DT_MEDIUM) end
    if menu.SetDrawLayer and DL_OVERLAY then menu:SetDrawLayer(DL_OVERLAY) end
    if menu.SetDrawLevel then menu:SetDrawLevel(9300) end

    local bg = WINDOW_MANAGER:CreateControl(nil, menu, CT_BACKDROP)
    bg:SetAnchorFill(menu)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    menu.bg = bg
    self.themedMenu = menu
    self.themedMenuRows = {}
    self:RegisterScalableMenu(menu)

    local fragment = ZO_HUDFadeSceneFragment:New(menu, nil, 0)
    fragment:SetConditional(function()
        return self.themedMenuOpen == true and self:ShouldShow()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.themedMenuFragment = fragment
    return menu
end

function UI:ShowThemedMenu(anchorControl, entries, options)
    options = options or {}

    -- Clicking the same anchor a second time closes its popup. The optional
    -- parent reference also gives dialog-owned menus an explicit lifecycle.
    if self.themedMenuOpen and self.themedMenu and not self.themedMenu:IsHidden()
        and self.themedMenuAnchor == anchorControl
        and self.themedMenuParent == options.parentWindow then
        self:HideThemedMenu()
        return
    end

    self:HideThemedMenu()
    if self.HidePlayerAssignmentDropdown then self:HidePlayerAssignmentDropdown() end
    if self.HideTrialDropdown then self:HideTrialDropdown() end

    local menu = ensureThemedMenu(self)
    local palette = self:GetPalette()
    local menuEntries = entries or {}
    local width = tonumber(options.width) or THEMED_MENU_WIDTH
    local rowLayouts = {}
    local height = THEMED_MENU_PADDING * 2
    for index, entry in ipairs(menuEntries) do
        local text = getThemedMenuText(entry.label, entry)
        local separator = entry.separator == true or text == " "
        local header = entry.header == true or (not entry.callback and text:match("^%-%-.*%-%-$") ~= nil)
        local rowHeight = separator and THEMED_MENU_SEPARATOR_HEIGHT
            or (header and THEMED_MENU_HEADER_HEIGHT or THEMED_MENU_ROW_HEIGHT)
        rowLayouts[index] = {height = rowHeight, separator = separator, header = header}
        height = height + rowHeight + 1
    end
    height = height - 1
    self:SetBackdropPalette(menu.bg, palette.background, palette.backgroundEdge)
    menu:SetDimensions(width, height)

    local y = THEMED_MENU_PADDING
    for index, entry in ipairs(menuEntries) do
        local layout = rowLayouts[index]
        local row = ensureThemedMenuRow(self, index)
        local button = row.button
        local text, tone = getThemedMenuText(entry.label, entry)
        local isSeparator = layout.separator
        local isHeader = layout.header
        local isDisabled = entry.disabled == true or isHeader or isSeparator

        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, menu, TOPLEFT, THEMED_MENU_PADDING, y)
        button:SetDimensions(width - (THEMED_MENU_PADDING * 2), layout.height)
        button.entry = entry
        button.palette = palette
        button.rowBg = row.bg
        button.rowLabel = row.label
        row.label:SetText(isSeparator and "" or text)
        row.label:SetFont(getThemedFont("MEDIUM_FONT", isHeader and 13 or 14))
        row.label:SetHidden(isSeparator)
        row.divider:SetHidden(not isSeparator)
        row.bg:SetHidden(isSeparator)
        button:SetMouseEnabled(not isDisabled and entry.callback ~= nil)
        button:SetAlpha(entry.disabled and 0.82 or 1)

        if isSeparator then
            -- A fine divider line carries theme colors without a hard-coded fill.
            row.divider:SetColor(unpack(palette.divider))
        else
            row.bg:SetCenterColor(unpack(entry.selected and palette.activeRow or palette.row))
            row.bg:SetEdgeColor(unpack(entry.selected and palette.activeEdge or palette.rowEdge))
            local textColor = isHeader and palette.section or getThemedMenuToneColor(palette, tone)
            if entry.disabled and not isHeader then textColor = palette.section end
            if entry.selected then textColor = palette.activeText end
            row.label:SetColor(unpack(textColor))
            button.entry.textColor = textColor
        end
        button:SetHidden(false)
        y = y + layout.height + 1
    end
    for index = #menuEntries + 1, #self.themedMenuRows do
        self.themedMenuRows[index].button:SetHidden(true)
    end

    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local anchor = anchorControl or GuiRoot
    local anchorLeft = anchor.GetLeft and anchor:GetLeft() or (rootLeft + 20)
    local anchorRight = anchor.GetRight and anchor:GetRight() or (anchorLeft + 220)
    local anchorTop = anchor.GetTop and anchor:GetTop() or (rootTop + 100)
    local anchorBottom = anchor.GetBottom and anchor:GetBottom() or (anchorTop + 20)
    local scaledWidth = width * (self:GetMenuScalePercent() / 100)
    local scaledHeight = height * (self:GetMenuScalePercent() / 100)
    local x = anchorRight + 4
    if x + scaledWidth > rootLeft + rootWidth - 4 then x = anchorLeft - scaledWidth - 4 end
    x = math.max(rootLeft + 4, math.min(x, rootLeft + rootWidth - scaledWidth - 4))
    local yPos = anchorTop
    if yPos + scaledHeight > rootTop + rootHeight - 4 then yPos = anchorBottom - scaledHeight end
    yPos = math.max(rootTop + 4, math.min(yPos, rootTop + rootHeight - scaledHeight - 4))

    menu:ClearAnchors()
    menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, yPos - rootTop)
    menu:SetAlpha(self:GetWindowRootAlpha())
    self.themedMenuAnchor = anchorControl
    self.themedMenuParent = options.parentWindow
    self.themedMenuOpen = true
    menu:SetHidden(false)
    if menu.BringToTop then menu:BringToTop() end
end

-- Theme-aware player picker used for assigning/swapping an empty position.
-- ESO's default context menu uses a fixed black palette, so this dedicated popup
-- follows the add-on's active theme (including custom themes) instead.
local ASSIGNMENT_PLAYER_MENU_WIDTH = 330
local ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT = 29
local ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT = 28
local ASSIGNMENT_PLAYER_MENU_PADDING = 5

function UI:HidePlayerAssignmentDropdown()
    self.playerAssignmentMenuOpen = false
    self.playerAssignmentMenuAnchor = nil
    if self.playerAssignmentMenu then
        self.playerAssignmentMenu:SetHidden(true)
    end
end

local function ensurePlayerAssignmentMenuRow(self, index)
    local row = self.playerAssignmentMenuRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    local menu = self.playerAssignmentMenu
    row = {}
    row.button = wm:CreateControl(nil, menu, CT_BUTTON)
    row.button:SetMouseEnabled(true)

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(TOPLEFT, row.button, TOPLEFT, 8, 0)
    row.label:SetAnchor(BOTTOMRIGHT, row.button, BOTTOMRIGHT, -6, 0)
    row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetMouseEnabled(false)

    row.button:SetHandler("OnMouseEnter", function(control)
        local palette = control.palette or UI:GetPalette()
        if control.entry and not control.entry.disabled then
            control.rowBg:SetCenterColor(unpack(palette.hoverRow))
            control.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
            control.rowLabel:SetColor(unpack(palette.hoverText))
        end
    end)
    row.button:SetHandler("OnMouseExit", function(control)
        local palette = control.palette or UI:GetPalette()
        control.rowBg:SetCenterColor(unpack(palette.row))
        control.rowBg:SetEdgeColor(unpack(palette.rowEdge))
        local entry = control.entry
        local textColor = entry and entry.disabled and palette.section
            or (entry and entry.tone and getThemedMenuToneColor(palette, entry.tone) or palette.text)
        control.rowLabel:SetColor(unpack(textColor))
    end)
    row.button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        local entry = control.entry
        if not entry or entry.disabled then return end
        UI:HidePlayerAssignmentDropdown()
        if entry.callback then entry.callback() end
    end)

    row.button.bg = row.bg
    row.button.label = row.label
    row.button.rowBg = row.bg
    row.button.rowLabel = row.label
    self.playerAssignmentMenuRows[index] = row
    return row
end

local function ensurePlayerAssignmentMenu(self)
    if self.playerAssignmentMenu then
        self.playerAssignmentMenuRows = self.playerAssignmentMenuRows or {}
        return self.playerAssignmentMenu
    end

    local wm = WINDOW_MANAGER
    local menu = wm:CreateTopLevelWindow("TrialPositionsPlayerAssignmentDropdown")
    menu:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH, 60)
    menu:SetHidden(true)
    menu:SetMovable(false)
    menu:SetMouseEnabled(true)
    menu:SetClampedToScreen(true)
    if menu.SetDrawTier and DT_MEDIUM then menu:SetDrawTier(DT_MEDIUM) end
    if menu.SetDrawLayer and DL_OVERLAY then menu:SetDrawLayer(DL_OVERLAY) end
    if menu.SetDrawLevel then menu:SetDrawLevel(9200) end

    local bg = wm:CreateControl(nil, menu, CT_BACKDROP)
    bg:SetAnchorFill(menu)
    bg:SetEdgeTexture(nil, 1, 1, 1)

    local header = wm:CreateControl(nil, menu, CT_BACKDROP)
    header:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH - (ASSIGNMENT_PLAYER_MENU_PADDING * 2), ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT)
    header:SetAnchor(TOPLEFT, menu, TOPLEFT, ASSIGNMENT_PLAYER_MENU_PADDING, ASSIGNMENT_PLAYER_MENU_PADDING)
    header:SetEdgeTexture(nil, 1, 1, 1)

    local title = wm:CreateControl(nil, header, CT_LABEL)
    title:SetAnchor(TOPLEFT, header, TOPLEFT, 7, 0)
    title:SetAnchor(BOTTOMRIGHT, header, BOTTOMRIGHT, -5, 0)
    title:SetFont(getThemedFont("MEDIUM_FONT", 14))
    title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    title:SetMouseEnabled(false)

    menu.bg = bg
    menu.header = header
    menu.title = title
    self.playerAssignmentMenu = menu
    self.playerAssignmentMenuRows = {}
    self:RegisterScalableMenu(menu)

    -- Keep this overlay on the same HUD/UI scenes as the main add-on panel.
    local fragment = ZO_HUDFadeSceneFragment:New(menu, nil, 0)
    fragment:SetConditional(function()
        return self.playerAssignmentMenuOpen == true and self:ShouldShow()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.playerAssignmentMenuFragment = fragment
    return menu
end

function UI:ShowPlayerAssignmentDropdown(anchorControl, title, entries)
    if not anchorControl then return end
    if self.playerAssignmentMenuOpen and self.playerAssignmentMenu
        and not self.playerAssignmentMenu:IsHidden()
        and self.playerAssignmentMenuAnchor == anchorControl then
        self:HidePlayerAssignmentDropdown()
        return
    end
    self:HidePlayerAssignmentDropdown()
    if self.HideThemedMenu then self:HideThemedMenu() end
    if self.HideTrialDropdown then self:HideTrialDropdown() end

    local menu = ensurePlayerAssignmentMenu(self)
    local palette = self:GetPalette()
    local visibleEntries = entries or {}
    if #visibleEntries == 0 then
        visibleEntries = {{label = "No eligible players", disabled = true}}
    end

    self:SetBackdropPalette(menu.bg, palette.background, palette.backgroundEdge)
    self:SetBackdropPalette(menu.header, palette.header, palette.headerEdge)
    menu.title:SetText(title or "Assign player")
    menu.title:SetColor(unpack(palette.title))

    local padding = ASSIGNMENT_PLAYER_MENU_PADDING
    local rowStep = ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT + 1
    local height = padding * 2 + ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT + 3
        + (#visibleEntries * rowStep) - 1
    menu:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH, height)

    for index, entry in ipairs(visibleEntries) do
        local row = ensurePlayerAssignmentMenuRow(self, index)
        local button = row.button
        button:ClearAnchors()
        button:SetAnchor(TOPLEFT, menu, TOPLEFT, padding, padding + ASSIGNMENT_PLAYER_MENU_HEADER_HEIGHT + 3 + ((index - 1) * rowStep))
        button:SetDimensions(ASSIGNMENT_PLAYER_MENU_WIDTH - (padding * 2), ASSIGNMENT_PLAYER_MENU_ROW_HEIGHT)
        button.entry = entry
        button.palette = palette
        button.rowBg = row.bg
        button.rowLabel = row.label
        row.bg:SetCenterColor(unpack(palette.row))
        row.bg:SetEdgeColor(unpack(palette.rowEdge))
        row.label:SetText(entry.label or "")
        row.label:SetFont(getThemedFont("MEDIUM_FONT", 14))
        local rowTextColor = entry.disabled and palette.section
            or (entry.tone and getThemedMenuToneColor(palette, entry.tone) or palette.text)
        row.label:SetColor(unpack(rowTextColor))
        button:SetAlpha(entry.disabled and 0.8 or 1)
        button:SetHidden(false)
    end
    for index = #visibleEntries + 1, #self.playerAssignmentMenuRows do
        self.playerAssignmentMenuRows[index].button:SetHidden(true)
    end

    -- Place the popup beside the clicked assignment row, choosing the side that
    -- has room and clamping vertically so it remains fully visible.
    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local anchorLeft = anchorControl.GetLeft and anchorControl:GetLeft() or (rootLeft + 20)
    local anchorRight = anchorControl.GetRight and anchorControl:GetRight() or (anchorLeft + 220)
    local anchorTop = anchorControl.GetTop and anchorControl:GetTop() or (rootTop + 100)
    local menuScale = self:GetMenuScalePercent() / 100
    local scaledWidth = ASSIGNMENT_PLAYER_MENU_WIDTH * menuScale
    local scaledHeight = height * menuScale
    local x = anchorRight + 6
    if x + scaledWidth > rootLeft + rootWidth - 4 then
        x = anchorLeft - scaledWidth - 6
    end
    x = math.max(rootLeft + 4, math.min(x, rootLeft + rootWidth - scaledWidth - 4))
    local y = anchorTop - 5
    if y + scaledHeight > rootTop + rootHeight - 4 then
        y = rootTop + rootHeight - scaledHeight - 4
    end
    y = math.max(rootTop + 4, y)

    menu:ClearAnchors()
    menu:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
    menu:SetAlpha(self:GetWindowRootAlpha())
    self.playerAssignmentMenuAnchor = anchorControl
    self.playerAssignmentMenuOpen = true
    menu:SetHidden(false)
end

-- The footer trial selector uses a dedicated top-level popup so its entire
-- surface (background, rows, type and hover/selected states) follows the same
-- palette as the main HUD, including user-created Custom presets.
local TRIAL_DROPDOWN_WIDTH = 250
local TRIAL_DROPDOWN_ROW_HEIGHT = 27
local TRIAL_DROPDOWN_ROW_GAP = 1
local TRIAL_DROPDOWN_PADDING = 7

function UI:HideTrialDropdown()
    self.trialDropdownOpen = false
    if self.trialDropdown then
        self.trialDropdown:SetHidden(true)
    end
end

function UI:UpdateTrialDropdownRow(row)
    if not row or not row.button then return end
    local p = self:GetPalette()
    local isSelected = row.zoneId == self:GetSelectedZoneId()
    local bgColor, edgeColor, textColor

    if row.isHovered then
        bgColor, edgeColor, textColor = p.hoverRow, p.hoverEdge, p.hoverText
    elseif isSelected then
        bgColor, edgeColor, textColor = p.activeRow, p.activeEdge, p.activeText
    else
        bgColor, edgeColor, textColor = p.row, p.rowEdge, p.text
    end

    row.bg:SetCenterColor(unpack(bgColor))
    row.bg:SetEdgeColor(unpack(edgeColor))
    row.label:SetColor(unpack(textColor))
    row.marker:SetColor(unpack(p.activeMark))
    row.marker:SetHidden(not isSelected)
end

function UI:RegisterTrialDropdownFragment()
    if self.trialDropdownFragment or not self.trialDropdown then return end
    local fragment = ZO_HUDFadeSceneFragment:New(self.trialDropdown, nil, 0)
    fragment:SetConditional(function()
        return self.trialDropdownOpen == true and self:ShouldShow()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    self.trialDropdownFragment = fragment
end

function UI:EnsureTrialDropdown()
    if self.trialDropdown then
        self:RegisterTrialDropdownFragment()
        return
    end

    local wm = WINDOW_MANAGER
    -- Use a real TopLevelWindow rather than a GuiRoot child control. ESO's UI
    -- scene system and mouse hit testing treat top-level windows consistently,
    -- even when the list extends beyond the compact main panel.
    local dropdown = wm:CreateTopLevelWindow("TrialPositionsTrialDropdownWindow")
    dropdown:SetDimensions(TRIAL_DROPDOWN_WIDTH, 10)
    dropdown:SetHidden(true)
    dropdown:SetMovable(false)
    dropdown:SetMouseEnabled(true)
    dropdown:SetClampedToScreen(true)
    if dropdown.SetDrawTier and DT_MEDIUM then dropdown:SetDrawTier(DT_MEDIUM) end
    if dropdown.SetDrawLayer and DL_OVERLAY then dropdown:SetDrawLayer(DL_OVERLAY) end
    if dropdown.SetDrawLevel then dropdown:SetDrawLevel(9100) end
    self.trialDropdown = dropdown
    self:RegisterScalableMenu(dropdown)

    local bg = wm:CreateControl(nil, dropdown, CT_BACKDROP)
    bg:SetAnchorFill(dropdown)
    bg:SetDrawLevel(0)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    self.trialDropdownBg = bg
    self.trialDropdownRows = {}

    self:RegisterTrialDropdownFragment()
end

function UI:EnsureTrialDropdownRow(index)
    self:EnsureTrialDropdown()
    local row = self.trialDropdownRows[index]
    if row then return row end

    local wm = WINDOW_MANAGER
    row = {}
    row.button = wm:CreateControl(nil, self.trialDropdown, CT_BUTTON)
    row.button:SetDimensions(TRIAL_DROPDOWN_WIDTH - (TRIAL_DROPDOWN_PADDING * 2), TRIAL_DROPDOWN_ROW_HEIGHT)
    row.button:SetMouseEnabled(true)
    row.button:SetClickSound("Click")
    row.button:SetDrawLevel(2)

    row.bg = wm:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetDrawLevel(0)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.marker = wm:CreateControl(nil, row.button, CT_LABEL)
    row.marker:SetDimensions(14, TRIAL_DROPDOWN_ROW_HEIGHT)
    row.marker:SetAnchor(LEFT, row.button, LEFT, 5, 0)
    row.marker:SetFont(getThemedFont("BOLD_FONT", 13))
    row.marker:SetText("◆")
    row.marker:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetDrawLevel(3)

    row.label = wm:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(LEFT, row.marker, RIGHT, 3, 0)
    row.label:SetAnchor(RIGHT, row.button, RIGHT, -6, 0)
    -- Match the assignment-row typography in the main HUD exactly.
    row.label:SetFont(getThemedFont("BOLD_FONT", 15))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetDrawLevel(3)

    row.button:SetHandler("OnMouseEnter", function()
        row.isHovered = true
        self:UpdateTrialDropdownRow(row)
    end)
    row.button:SetHandler("OnMouseExit", function()
        row.isHovered = false
        self:UpdateTrialDropdownRow(row)
    end)
    -- Use OnMouseUp (not OnClicked) like the mechanic rows in the live HUD.
    -- This is the reliable ESO input path already used throughout Trial Positions.
    row.button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        local zoneId = row.zoneId
        self:HideTrialDropdown()
        if zoneId and zoneId ~= self:GetSelectedZoneId() then
            self:SetSelectedTrial(zoneId, true)
        end
    end)

    self.trialDropdownRows[index] = row
    return row
end

function UI:ShowTrialDropdown(anchorControl)
    if not anchorControl then return end
    if self.HideThemedMenu then self:HideThemedMenu() end
    if self.HidePlayerAssignmentDropdown then self:HidePlayerAssignmentDropdown() end
    self:EnsureTrialDropdown()

    local dropdown = self.trialDropdown
    if self.trialDropdownOpen and not dropdown:IsHidden() then
        self:HideTrialDropdown()
        return
    end

    local trials = TP.GetSortedTrialZones and TP.GetSortedTrialZones() or {}
    if #trials == 0 then return end

    local p = self:GetPalette()
    local rowStep = TRIAL_DROPDOWN_ROW_HEIGHT + TRIAL_DROPDOWN_ROW_GAP
    local popupHeight = (#trials * rowStep) - TRIAL_DROPDOWN_ROW_GAP + (TRIAL_DROPDOWN_PADDING * 2)
    self:SetBackdropPalette(self.trialDropdownBg, p.background, p.backgroundEdge)
    dropdown:SetDimensions(TRIAL_DROPDOWN_WIDTH, popupHeight)

    for index, trial in ipairs(trials) do
        local row = self:EnsureTrialDropdownRow(index)
        row.zoneId = trial.zoneId
        row.name = trial.name
        row.isHovered = false
        row.button:ClearAnchors()
        row.button:SetAnchor(
            TOPLEFT, dropdown, TOPLEFT, TRIAL_DROPDOWN_PADDING,
            TRIAL_DROPDOWN_PADDING + ((index - 1) * rowStep)
        )
        row.button:SetDimensions(TRIAL_DROPDOWN_WIDTH - (TRIAL_DROPDOWN_PADDING * 2), TRIAL_DROPDOWN_ROW_HEIGHT)
        row.label:SetText(trial.name)
        row.marker:SetFont(getThemedFont("BOLD_FONT", 13))
        row.label:SetFont(getThemedFont("BOLD_FONT", 15))
        row.button:SetHidden(false)
        self:UpdateTrialDropdownRow(row)
    end

    for index = #trials + 1, #self.trialDropdownRows do
        self.trialDropdownRows[index].button:SetHidden(true)
    end

    -- Anchor the independent top-level popup to the selector and keep it inside
    -- the screen. It opens upward if there is not enough room below the footer.
    dropdown:ClearAnchors()
    local screenHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 0
    local selectorBottom = anchorControl.GetBottom and anchorControl:GetBottom() or nil
    local scaledPopupHeight = popupHeight * (self:GetMenuScalePercent() / 100)
    if screenHeight > 0 and selectorBottom and selectorBottom + scaledPopupHeight + 4 > screenHeight then
        dropdown:SetAnchor(BOTTOMLEFT, anchorControl, TOPLEFT, 0, -3)
    else
        dropdown:SetAnchor(TOPLEFT, anchorControl, BOTTOMLEFT, 0, 3)
    end

    dropdown:SetAlpha(self:GetWindowRootAlpha())
    self.trialDropdownOpen = true
    dropdown:SetHidden(false)
end

function UI:ApplyOpacity()
    if not self.window then return end
    local alpha = self:GetWindowRootAlpha()
    local palette = self:GetPalette()

    -- At 90 the original per-theme surface alpha is preserved. From 91 to 100
    -- the panel/header surfaces progressively become fully opaque. At 100 the
    -- main backdrop and header are alpha 1, not merely a 100%-alpha control
    -- containing a still-translucent RGBA texture.
    if self.bg then
        self.bg:SetAlpha(alpha)
        self:SetBackdropPalette(self.bg, palette.background, palette.backgroundEdge)
    end
    if self.headerBg then
        self.headerBg:SetAlpha(alpha)
        self:SetBackdropPalette(self.headerBg, palette.header, palette.headerEdge)
    end
    if self.headerAccent then self.headerAccent:SetAlpha(alpha) end
    if self.title then self.title:SetAlpha(alpha) end
    if self.versionLabel then self.versionLabel:SetAlpha(alpha) end
    if self.feedbackButton then self.feedbackButton:SetAlpha(alpha) end
    if self.feedbackLabel then self.feedbackLabel:SetAlpha(alpha) end
    if self.scrollViewport then
        -- The scroll child inherits the viewport alpha; do not apply it twice.
        self.scrollViewport:SetAlpha(alpha)
    elseif self.container then
        self.container:SetAlpha(alpha)
    end
    if self.trialDropdown then self.trialDropdown:SetAlpha(alpha) end
    if self.trialDropdownBg then
        self:SetBackdropPalette(self.trialDropdownBg, palette.background, palette.backgroundEdge)
    end
    if self.footerDivider then self.footerDivider:SetAlpha(alpha) end
    if self.trialSelector then self.trialSelector:SetAlpha(alpha) end
    if self.trialLabel then self.trialLabel:SetAlpha(alpha) end

    if self.themedMenu and not self.themedMenu:IsHidden() then
        self.themedMenu:SetAlpha(alpha)
        self:SetBackdropPalette(self.themedMenu.bg, palette.background, palette.backgroundEdge)
    end
    if self.playerAssignmentMenu and not self.playerAssignmentMenu:IsHidden() then
        self.playerAssignmentMenu:SetAlpha(alpha)
        self:SetBackdropPalette(self.playerAssignmentMenu.bg, palette.background, palette.backgroundEdge)
        self:SetBackdropPalette(self.playerAssignmentMenu.header, palette.header, palette.headerEdge)
    end
    if self.assignmentChatTooltip and not self.assignmentChatTooltip:IsHidden() then
        self.assignmentChatTooltip:SetAlpha(alpha)
        self:SetBackdropPalette(self.assignmentChatTooltip.bg, palette.header, palette.headerEdge)
        self.assignmentChatTooltip.icon:SetColor(unpack(palette.accent or palette.activeMark or palette.text))
        self.assignmentChatTooltip.label:SetColor(unpack(palette.text or palette.title))
    end

    self:ApplyAuxiliaryWindowOpacity(TP.CustomMechanicEditor)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomTransferWindow)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomExportPicker)
    self:ApplyAuxiliaryWindowOpacity(TP.CustomAssignmentBinWindow)
end

function UI:ApplyTheme()
    if not self.window then return end
    self:HideTrialDropdown()
    self:HideAssignmentChatTooltip()
    local p = self:GetPalette()
    if self.bg then
        self:SetBackdropPalette(self.bg, p.background, p.backgroundEdge)
    end
    if self.headerBg then
        self:SetBackdropPalette(self.headerBg, p.header, p.headerEdge)
    end
    if self.headerAccent then
        self.headerAccent:SetCenterColor(unpack(p.accent))
        self.headerAccent:SetEdgeColor(unpack(p.accent))
    end
    if self.title then
        self.title:SetFont(getThemedFont("BOLD_FONT", 15))
        self.title:SetColor(unpack(p.title))
    end
    if self.versionLabel then
        self.versionLabel:SetFont(getThemedFont("BOLD_FONT", 10))
        self.versionLabel:SetColor(unpack(p.zoneText))
    end
    if self.feedbackLabel then
        self.feedbackLabel:SetFont(getThemedFont("BOLD_FONT", 11))
        self.feedbackLabel:SetColor(unpack(p.title))
    end
    if self.footerDivider then
        self.footerDivider:SetColor(unpack(p.zoneText))
    end
    self:ApplyOpacity()

    -- Recreate dynamic rows so labels, selected states and hover handlers use
    -- the newly selected palette without changing any assignment data.
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

function UI:Create()
    local wm = WINDOW_MANAGER
    if self.window then return end

    self.window = wm:CreateTopLevelWindow("TrialPositionsPanel")
    self.window:SetDimensions(280, 260)
    self.window:SetHidden(true)
    self.window:SetHandler("OnHide", function()
        if self.CloseCustomAssignmentChildWindows then
            self:CloseCustomAssignmentChildWindows()
        end
        -- ESO scene changes can hide the panel without using /tp. Treat that
        -- exactly like closing: unregister runtime listeners and cancel timers.
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    end)
    self.window:SetHandler("OnShow", function()
        -- Re-enter the active state only while the main window is actually
        -- visible. This also handles the HUD fragment showing it after a scene.
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    end)
    self.window:SetMovable(true)
    self.window:SetMouseEnabled(true)
    self.window:SetClampedToScreen(true)
    self:ApplyScale()

    local pos = TP.SV and TP.SV.panelPosition
    local savedX = type(pos) == "table" and tonumber(pos.x) or nil
    local savedY = type(pos) == "table" and tonumber(pos.y) or nil
    self.window:ClearAnchors()

    if savedX and savedY then
        -- Restore the last user-selected location. Clamp it to the current
        -- screen size so resolution/UI-scale changes cannot hide the panel.
        local rootWidth = GuiRoot:GetWidth() or 0
        local rootHeight = GuiRoot:GetHeight() or 0
        local maxX = math.max(0, rootWidth - self.window:GetWidth())
        local maxY = math.max(0, rootHeight - self.window:GetHeight())
        savedX = math.max(0, math.min(savedX, maxX))
        savedY = math.max(0, math.min(savedY, maxY))
        self.window:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, savedX, savedY)
    else
        -- A fresh profile starts in the middle of the screen. Once the user
        -- moves the panel, OnMoveStop stores its position for future sessions.
        self.window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    end

    self.window:SetHandler("OnMoveStop", function()
        if not TP.SV then return end
        local left, top = self.window:GetLeft(), self.window:GetTop()
        local rootLeft = GuiRoot:GetLeft() or 0
        local rootTop = GuiRoot:GetTop() or 0
        if type(left) == "number" and type(top) == "number" then
            TP.SV.panelPosition = {
                x = math.max(0, left - rootLeft),
                y = math.max(0, top - rootTop),
            }
        end
    end)

    -- Theme-aware frame and header; dark is the default palette.
    local p = self:GetPalette()
    local bg = wm:CreateControl("TrialPositionsPanel_BG", self.window, CT_BACKDROP)
    bg:SetAnchorFill(self.window)
    self:SetBackdropPalette(bg, p.background, p.backgroundEdge)
    bg:SetEdgeTexture(nil, 1, 1, 1)
    bg:SetDrawLevel(0)
    self.bg = bg

    self.headerBg = wm:CreateControl("TrialPositionsPanel_HeaderBG", self.window, CT_BACKDROP)
    self.headerBg:SetDimensions(280, 38)
    self.headerBg:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
    self:SetBackdropPalette(self.headerBg, p.header, p.headerEdge)
    self.headerBg:SetEdgeTexture(nil, 1, 1, 1)
    self.headerBg:SetDrawLevel(1)

    self.headerAccent = wm:CreateControl("TrialPositionsPanel_HeaderAccent", self.window, CT_BACKDROP)
    self.headerAccent:SetDimensions(3, 24)
    self.headerAccent:SetAnchor(LEFT, self.headerBg, LEFT, 9, 0)
    self.headerAccent:SetCenterColor(unpack(p.accent))
    self.headerAccent:SetEdgeColor(unpack(p.accent))
    self.headerAccent:SetDrawLevel(2)

    self.title = wm:CreateControl("TrialPositionsPanel_Title", self.window, CT_LABEL)
    self.title:SetFont(getThemedFont("BOLD_FONT", 15))
    self.title:SetDimensions(96, 30)
    self.title:SetAnchor(LEFT, self.headerBg, LEFT, 19, 0)
    self.title:SetText("TrialPositions")
    self.title:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    self.title:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.title:SetColor(unpack(p.title))
    self.title:SetDrawLevel(3)

    self.versionLabel = wm:CreateControl("TrialPositionsPanel_VersionLabel", self.window, CT_LABEL)
    self.versionLabel:SetFont(getThemedFont("BOLD_FONT", 10))
    self.versionLabel:SetDimensions(84, 22)
    self.versionLabel:SetAnchor(LEFT, self.title, RIGHT, 0, 1)
    self.versionLabel:SetText("v" .. TP.VERSION.display)
    self.versionLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    self.versionLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.versionLabel:SetColor(unpack(p.zoneText))
    self.versionLabel:SetDrawLevel(3)
    self.versionLabel:SetMouseEnabled(false)

    -- The title bar is a dedicated drag handle. It has no click action and
    -- never opens chat; dragging it moves the panel and saves its new position.
    local titleDragHandle = wm:CreateControl("TrialPositionsPanel_TitleDragHandle", self.window, CT_CONTROL)
    titleDragHandle:SetDimensions(280, 38)
    titleDragHandle:SetAnchor(TOPLEFT, self.window, TOPLEFT, 0, 0)
    self.titleDragHandle = titleDragHandle
    titleDragHandle:SetDrawLevel(4)
    titleDragHandle:SetMouseEnabled(true)
    titleDragHandle:SetHandler("OnMouseDown", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.window:StartMoving()
        end
    end)
    titleDragHandle:SetHandler("OnMouseUp", function(_, button)
        if button == MOUSE_BUTTON_INDEX_LEFT then
            self.window:StopMovingOrResizing()
        end
    end)

    -- A small theme-colored Feedback action sits at the far right of the title
    -- bar. Its higher draw level places it above the full-width drag handle,
    -- so the button receives clicks without starting a panel drag.
    self.feedbackButton = wm:CreateControl("TrialPositionsPanel_FeedbackButton", self.window, CT_BUTTON)
    self.feedbackButton:SetDimensions(60, 28)
    self.feedbackButton:SetAnchor(RIGHT, self.headerBg, RIGHT, -9, 0)
    self.feedbackButton:SetMouseEnabled(true)
    self.feedbackButton:SetDrawLevel(6)
    if self.feedbackButton.SetClickSound then
        self.feedbackButton:SetClickSound("Click")
    end

    self.feedbackLabel = wm:CreateControl("TrialPositionsPanel_FeedbackLabel", self.feedbackButton, CT_LABEL)
    self.feedbackLabel:SetFont(getThemedFont("BOLD_FONT", 11))
    self.feedbackLabel:SetText("Feedback")
    self.feedbackLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    self.feedbackLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    self.feedbackLabel:SetAnchorFill(self.feedbackButton)
    self.feedbackLabel:SetColor(unpack(p.title))
    self.feedbackLabel:SetDrawLevel(7)
    if self.feedbackLabel.SetMouseEnabled then
        self.feedbackLabel:SetMouseEnabled(false)
    end

    self.feedbackButton:SetHandler("OnMouseUp", function(_, button, upInside)
        if button == MOUSE_BUTTON_INDEX_LEFT and upInside then
            TP.OpenFeedbackMail()
        end
    end)

    -- Mechanic/assignment rows live in an ESO scroll container. The window
    -- grows naturally until 200% of its normal height; only then does overflow
    -- scroll internally. Scrollbar visuals stay hidden and the footer stays fixed.
    local scrollViewport = wm:CreateControlFromVirtual(
        "TrialPositionsPanel_ScrollViewport", self.window, "ZO_ScrollContainer")
    if scrollViewport then
        ZO_Scroll_Initialize(scrollViewport)

        -- Keep native scrolling ENABLED. In this ESO template setting
        -- useScrollbar=false also disables the scroll path on some client
        -- builds, so keep the native scroll path enabled and suppress only
        -- the known visual decoration controls.
        scrollViewport.useScrollbar = true
        scrollViewport.scrollIndicatorEnabled = false
        scrollViewport.useFadeGradient = false

        scrollViewport:SetAnchor(TOPLEFT, self.window, TOPLEFT, 10, 66)
        scrollViewport:SetDimensions(260, 180)
        local scrollArea = getNamedChildSafe(scrollViewport, "Scroll")
        local scrollChild = scrollArea and getNamedChildSafe(scrollArea, "ScrollChild")
            or getNamedChildSafe(scrollViewport, "ScrollChild")
        if scrollChild then
            self.scrollViewport = scrollViewport
            self.scrollArea = scrollArea or (scrollChild.GetParent and scrollChild:GetParent())
            self.container = scrollChild
            self:InstallHiddenScrollbarHooks()
            -- Leave the template's parent/anchor relationship intact until
            -- ApplyAdaptivePanelWidth stretches the actual scroll area.
            self.container:SetDimensions(260, 180)
            self:HideScrollDecorations()
        end
    end

    -- Safe fallback for API/test environments where the ESO virtual scroll
    -- template is unavailable. The live ESO client uses ZO_ScrollContainer.
    if not self.container then
        self.container = wm:CreateControl("TrialPositionsPanel_Container", self.window, CT_CONTROL)
        self.container:SetAnchor(TOPLEFT, self.window, TOPLEFT, 10, 66)
        self.container:SetDimensions(260, 180)
    end

    self:EnsureTrialDropdown()
    self:ApplyOpacity()
end
-- Controls created for the scrolling assignment list are retained and reused.
-- ESO controls cannot be destroyed at runtime; hiding them and dropping their
-- Lua references would leave orphaned controls attached to the UI tree.
function UI:BeginListControlReuse()
    self.listControlPools = self.listControlPools or {}
    for _, poolsByKey in pairs(self.listControlPools) do
        for _, pool in pairs(poolsByKey) do
            pool.cursor = 0
        end
    end
end

function UI:AcquireListControl(parent, controlType, poolKey)
    if not parent or not controlType or not poolKey then return nil end

    self.listControlPools = self.listControlPools or {}
    local poolsByKey = self.listControlPools[parent]
    if not poolsByKey then
        poolsByKey = {}
        self.listControlPools[parent] = poolsByKey
    end

    local pool = poolsByKey[poolKey]
    if not pool then
        pool = { controlType = controlType, controls = {}, cursor = 0 }
        poolsByKey[poolKey] = pool
    elseif pool.controlType ~= controlType then
        -- A pool key is a stable control identity; fail safely rather than
        -- accidentally reusing a control of the wrong ESO control type.
        error("TrialPositions list-control pool type mismatch: " .. tostring(poolKey))
    end

    pool.cursor = pool.cursor + 1
    local control = pool.controls[pool.cursor]
    if not control then
        control = WINDOW_MANAGER:CreateControl(nil, parent, controlType)
        pool.controls[pool.cursor] = control
    end
    -- Pooled controls may be placed at a different row or dialog position on
    -- the next render. Remove the previous anchor set before the caller lays
    -- the control out again.
    if control.ClearAnchors then control:ClearAnchors() end
    control.tpScrollAnchorKey = nil
    control.tpScrollAnchorY = nil
    control.tpScrollAnchorHeight = nil
    -- These fields belong only to currently rendered assignment labels. Clear
    -- them on pool reuse so a recycled control cannot receive another player's
    -- death-state update.
    control.tpAssignmentPlayerName = nil
    control.tpAssignmentUnitTag = nil
    control.tpAssignmentBaseText = nil
    control.tpAssignmentIsLocked = nil
    control.tpAssignmentIsDead = nil
    control:SetHidden(false)
    return control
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

    -- Use the same theme-aware top-level popup treatment as TrialPositions'
    -- menus. ESO's shared InformationTooltip has a fixed gold/ivory skin, which
    -- clashes with several built-in and user-created palettes.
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

    -- The tooltip follows the same HUD/UI scene lifecycle as the add-on's
    -- other top-level popups, and cannot outlive the active panel/action.
    local fragment = ZO_HUDFadeSceneFragment:New(tooltip, nil, 0)
    fragment:SetConditional(function()
        local action = self.assignmentChatTooltipAnchor
        return self.assignmentChatTooltipOpen == true
            and self:ShouldShow()
            and self.window and not self.window:IsHidden()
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
    tooltip.icon:SetColor(unpack(p.accent or p.activeMark or p.text))
    tooltip.label:SetFont(getThemedFont("MEDIUM_FONT", 12))
    tooltip.label:SetColor(unpack(p.text or p.title))
    tooltip:SetAlpha(self:GetWindowRootAlpha())

    -- Keep both action hints in one predictable place: immediately outside
    -- the main panel's upper-right corner, aligned with the title bar. The
    -- tooltip must never drift down to the panel's bottom or sit beside the
    -- individual action icon, where it can collide with mechanic headers.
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

    -- Prefer the upper-right outside edge. If the panel is too close to the
    -- screen's right edge, keep the same top alignment and flip to its left;
    -- never fall back to a bottom-of-panel placement.
    local x = panelRight + gap
    if x + scaledWidth > rootRight - screenPadding then
        x = panelLeft - scaledWidth - gap
    end
    -- On exceptionally narrow layouts where neither side can fit fully, pin
    -- the hint to the screen's upper-right corner rather than moving it down
    -- or allowing ESO's screen clamp to distort its intended placement.
    if x < rootLeft + screenPadding then
        x = rootRight - scaledWidth - screenPadding
    end
    x = math.max(rootLeft + screenPadding, math.min(x, rootRight - scaledWidth - screenPadding))

    local y = panelTop + 4
    y = math.max(rootTop + screenPadding, math.min(y, rootBottom - scaledHeight - screenPadding))

    tooltip:ClearAnchors()
    tooltip:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)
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

-- Both header actions share one pooled control implementation and the same
-- theme/hover/tooltip behavior. Only their icon, label and horizontal offset differ.
function UI:ShowAssignmentHeaderAction(actionKey, anchorControl, callback, palette,
    texturePath, tooltipText, rightOffset, allowRightClick, tooltipWidth, tooltipHeight)
    if not anchorControl or not callback or not palette or not self.container then return end

    local action = self[actionKey]
    if not action then
        action = WINDOW_MANAGER:CreateControl(nil, self.container, CT_BUTTON)
        action:SetDimensions(26, 24)
        action:SetMouseEnabled(true)
        action:SetDrawLevel(7)
        if action.SetClickSound then action:SetClickSound("Click") end

        local background = WINDOW_MANAGER:CreateControl(nil, action, CT_BACKDROP)
        background:SetAnchorFill(action)
        background:SetEdgeTexture(nil, 1, 1, 1)
        background:SetDrawLevel(8)
        background:SetMouseEnabled(false)

        local icon = WINDOW_MANAGER:CreateControl(nil, action, CT_TEXTURE)
        icon:SetDimensions(14, 14)
        icon:SetAnchor(CENTER, action, CENTER, 0, 0)
        icon:SetDrawLevel(9)
        icon:SetMouseEnabled(false)

        action.background = background
        action.icon = icon
        self[actionKey] = action
    end

    action:ClearAnchors()
    action:SetAnchor(RIGHT, anchorControl, RIGHT, rightOffset, 0)
    action:SetDimensions(26, 24)
    action:SetMouseEnabled(true)
    action.icon:SetTexture(texturePath)
    action.tpTooltipIcon = texturePath
    action.tpTooltipText = tooltipText
    action.tpTooltipWidth = tooltipWidth
    action.tpTooltipHeight = tooltipHeight

    local iconColor = palette.accent or palette.activeText or palette.text
    local defaultSurface = palette.typography == "light"
        and (palette.activeRow or palette.header or palette.row)
        or palette.row

    local function applyAppearance(hovered)
        local surface = hovered and palette.hoverRow or defaultSurface
        local edge = hovered and palette.hoverEdge or palette.activeEdge
        action.background:SetCenterColor(unpack(surface))
        action.background:SetEdgeColor(unpack(edge))
        action.icon:SetColor(unpack(iconColor))
    end

    applyAppearance(false)
    action:SetHandler("OnMouseEnter", function()
        applyAppearance(true)
        self:ShowAssignmentChatTooltip(action, palette)
    end)
    action:SetHandler("OnMouseExit", function()
        applyAppearance(false)
        self:HideAssignmentChatTooltip()
    end)
    action:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside then return end
        local isLeftClick = mouseButton == MOUSE_BUTTON_INDEX_LEFT
        local isAllowedRightClick = allowRightClick == true
            and mouseButton == MOUSE_BUTTON_INDEX_RIGHT
        if isLeftClick or isAllowedRightClick then
            self:HideAssignmentChatTooltip()
            -- ESO's assigned click sound is not consistently played for a
            -- right-button release on CT_BUTTON controls, so play it explicitly.
            if isAllowedRightClick then
                PlaySound("Click")
            end
            callback(mouseButton)
        end
    end)
    action:SetHidden(false)
end

function UI:ShowAssignmentChatAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentChatAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_send.dds",
        "Prepare assignments in group chat", -4)
end

function UI:ShowAssignmentShuffleAction(anchorControl, callback, palette)
    self:ShowAssignmentHeaderAction("assignmentShuffleAction", anchorControl, callback, palette,
        "TrialPositions/data/textures/assignment_shuffle.dds",
        "Left-click: Shuffle unlocked\nRight-click: Reset & shuffle all", -34, true, 284, 42)
end

-- Drag state is scoped to one active mechanic. The source control receives its
-- own OnMouseUp (including upInside=false), so no global event, timer or polling
-- is needed. The same handlers are shared by built-in and custom position rows.
function UI:BeginAssignmentDrag(control, contextKey, kind, zoneId, mechKey, trialKey,
    mechanicId, positionIndex, playerName, locked)
    if locked or type(playerName) ~= "string" or playerName == "@Missing"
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

function UI:TrackAssignmentDragTarget(control, contextKey, positionIndex, locked, palette, baseColor)
    local drag = self.assignmentDrag
    if not drag or drag.contextKey ~= contextKey then return false end
    if locked or positionIndex == drag.sourceIndex then
        if drag.targetControl and drag.targetBaseColor then
            drag.targetControl:SetColor(unpack(drag.targetBaseColor))
        end
        drag.targetControl = nil
        drag.targetIndex = nil
        drag.targetBaseColor = nil
        return false
    end

    if drag.targetControl and drag.targetControl ~= control and drag.targetBaseColor then
        drag.targetControl:SetColor(unpack(drag.targetBaseColor))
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

-- Shared expansion rule for every mechanic in every trial. A mechanic with a
-- saved slot table can show its complete positions even if every slot is still
-- @Missing. When one mechanic is selected, keep the others collapsed.
function UI:ShouldExpandMechanic(mechName, savedZone)
    local entries = savedZone and savedZone[mechName]
    local hasConfiguredSlots = type(entries) == "table" and #entries > 0
    return hasConfiguredSlots
        and (TP.lastMechanicShown == nil or TP.lastMechanicShown == mechName)
end

function UI:GetSelectedZoneId()
    if self.selectedZoneId and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId and TP.GetCurrentPlayerTrialZoneId()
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
    -- A manual choice is intentionally sticky when reopening the panel.
    if self.zoneSelectionSource == "manual" and self.selectedZoneId
        and TP.IsSupportedTrialZone(self.selectedZoneId) then
        return self.selectedZoneId
    end

    local actualZoneId = TP.GetCurrentPlayerTrialZoneId and TP.GetCurrentPlayerTrialZoneId()
    if actualZoneId then
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
        return actualZoneId
    end

    -- Outside a supported trial, use the alphabetically first trial unless
    -- the player has already made a manual selection.
    local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
    self.selectedZoneId = defaultZoneId
    self.zoneSelectionSource = "alphabetical"
    return self.selectedZoneId or self:GetSelectedZoneId()
end

function UI:SetSelectedTrial(zoneId, isManual)
    if not TP.IsSupportedTrialZone(zoneId) then return end
    self:HideTrialDropdown()
    self.selectedZoneId = zoneId
    if isManual then
        self.zoneSelectionSource = "manual"
    else
        self.zoneSelectionSource = "zone"
    end
    TP.lastMechanicShown = nil
    if self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

function UI:HandlePlayerActivated(deferRefresh)
    local previousZoneId = self.selectedZoneId
    local actualZoneId = TP.GetCurrentPlayerTrialZoneId and TP.GetCurrentPlayerTrialZoneId()
    local zoneChanged = false
    if actualZoneId then
        -- Entering/loading into a supported trial always selects that trial.
        -- A changed zone also invalidates the previously selected built-in or
        -- custom mechanic so a same-named mechanic cannot leak across trials.
        zoneChanged = actualZoneId ~= previousZoneId
        if zoneChanged then
            self:HideTrialDropdown()
            TP.lastMechanicShown = nil
            self.customLastMechanicId = nil
            TP.lastCustomMechanicShown = nil
            self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                and TP.GetCustomTrialKeyForZone(actualZoneId) or nil
            if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        end
        self.selectedZoneId = actualZoneId
        self.zoneSelectionSource = "zone"
    elseif not self.selectedZoneId or not TP.IsSupportedTrialZone(self.selectedZoneId) then
        local defaultZoneId = TP.GetAlphabeticalFirstTrialZoneId()
        zoneChanged = defaultZoneId ~= previousZoneId
        self.selectedZoneId = defaultZoneId
        self.zoneSelectionSource = "alphabetical"
        if zoneChanged then
            TP.lastMechanicShown = nil
            self.customLastMechanicId = nil
            TP.lastCustomMechanicShown = nil
            self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone
                and TP.GetCustomTrialKeyForZone(defaultZoneId) or nil
            if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        end
    end

    -- The activation callback requests deferred work to avoid duplicate roster
    -- refreshes, but a real zone transition still needs the visible list rebuilt
    -- immediately for the newly selected trial.
    if (not deferRefresh or zoneChanged) and self.panelEnabled
        and self.window and not self.window:IsHidden() then
        self:PopulateMechanicList()
    end
end

-- Death/revive events update only visible assignment labels for the affected
-- unit. The stored unit tag handles group members; the display-name comparison
-- also resolves the local player's player/group1 alias without rescanning roster data.
function UI:RefreshDeathIndicator(unitTag, eventIsDead)
    if not self.panelEnabled or not self.window or self.window:IsHidden() then return false end

    -- The C-level event filters guarantee a valid player/group unit tag.
    -- GetUnitDisplayName also resolves the local player's player/group1 alias,
    -- while the stored unit tag handles ordinary group members directly.
    local eventName = TP.NormalizeName(GetUnitDisplayName(unitTag))
    local changed = false
    for _, control in ipairs(self.buttons) do
        if control and control.tpAssignmentPlayerName and control.tpAssignmentBaseText
            and (control.tpAssignmentUnitTag == unitTag
                or control.tpAssignmentPlayerName == eventName) then
            -- Use the event payload only for the affected row. Never re-query
            -- every other visible player with IsUnitDead during this callback.
            if control.tpAssignmentIsDead ~= eventIsDead then
                local text = TP.FormatAssignmentStatusText(
                    control.tpAssignmentBaseText, eventIsDead, control.tpAssignmentIsLocked)
                control.tpAssignmentIsDead = eventIsDead
                control.tpFullAssignmentText = text
                control:SetText(text)
                changed = true
            end
        end
    end
    return changed
end

function UI:PopulateMechanicList()
    if not self.window or not self.container then self:Create() end
    self:HideTrialDropdown()
    self:ClearButtons()
    self:BeginListControlReuse()
    self:BeginAdaptiveWidthLayout()

    local currentZoneId = self:GetSelectedZoneId()
    local trialData = TP.GetTrialData(currentZoneId)
    if not trialData then return end
    local zoneName = zo_strformat("<<C:1>>", GetZoneNameById(currentZoneId))
    local wm = WINDOW_MANAGER
    local p = self:GetPalette()
    local offsetY = 0

    local sepTop = self:AcquireListControl(self.container, CT_TEXTURE, "builtInTopDivider")
    sepTop:SetDimensions(260, 1)
    sepTop.tpPanelWidthMode = "divider"
    sepTop:SetColor(unpack(p.divider))
    sepTop:SetAnchor(TOP, self.container, TOP, 0, offsetY)
    sepTop:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    table.insert(self.buttons, sepTop)
    offsetY = offsetY + 10

    local vetLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInSectionHeading")
    vetLabel:SetFont(getThemedFont("MEDIUM_FONT", 14))
    vetLabel:SetText("ASSIGNMENTS")
    vetLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    vetLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 0, offsetY)
    vetLabel:SetColor(unpack(p.section))
    table.insert(self.buttons, vetLabel)
    offsetY = offsetY + 21

    local clearAssignmentsButton = self:AcquireListControl(self.container, CT_BUTTON, "builtInClearButton")
    clearAssignmentsButton:SetDimensions(66, 22)
    clearAssignmentsButton:SetAnchor(TOPRIGHT, self.container, TOPRIGHT, -4, offsetY - 18)
    clearAssignmentsButton:SetMouseEnabled(true)
    clearAssignmentsButton:SetClickSound("Click")

    local clearAssignmentsLabel = clearAssignmentsButton.tpClearLabel
    if not clearAssignmentsLabel then
        clearAssignmentsLabel = wm:CreateControl(nil, clearAssignmentsButton, CT_LABEL)
        clearAssignmentsButton.tpClearLabel = clearAssignmentsLabel
    end
    clearAssignmentsLabel:SetFont(getThemedFont("MEDIUM_FONT", 12))
    clearAssignmentsLabel:SetText("clear all")
    clearAssignmentsLabel:SetColor(unpack(p.clearText))
    clearAssignmentsLabel:SetHorizontalAlignment(TEXT_ALIGN_RIGHT)
    if clearAssignmentsLabel.ClearAnchors then clearAssignmentsLabel:ClearAnchors() end
    clearAssignmentsLabel:SetAnchorFill(clearAssignmentsButton)

    clearAssignmentsButton:SetHandler("OnMouseEnter", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseExit", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseDown", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearPressedText))
    end)
    clearAssignmentsButton:SetHandler("OnMouseUp", function()
        clearAssignmentsLabel:SetColor(unpack(p.clearHoverText))
    end)

    clearAssignmentsButton:SetHandler("OnClicked", function()
        PlaySound(SOUNDS.DIALOG_ACCEPT)
        TP.savedAssignments = {}
        if TP.SV then
            TP.SV.savedAssignments = {}
            -- Clear assignment rows and their player locks for every custom
            -- trial, while preserving the custom trial/mechanic definitions.
            TP.SV.customAssignments = {}
        end
        TP.lastMechanicShown = nil
        -- Clear All also collapses the appended custom-assignment preview.
        -- Custom templates themselves remain intact; only their saved player
        -- assignments (including locks) are reset.
        self.customLastMechanicId = nil
        TP.lastCustomMechanicShown = nil

        TP.UI:PopulateMechanicList()
        TP.ClearChatEntry()
        TP.msg("|cFF5555All assignments cleared.|r")
    end)

    table.insert(self.buttons, clearAssignmentsButton)

    local mechOrder = TP.GetMechanicOrder(currentZoneId) or {}
    local savedZone = (TP.savedAssignments and TP.savedAssignments[currentZoneId]) or {}

    for index, mechName in ipairs(mechOrder) do
        local btn = self:AcquireListControl(self.container, CT_BUTTON, "builtInMechanicRow")
        btn:SetDimensions(260, 31)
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
        end
        activeMark:SetDimensions(3, 20)
        if activeMark.ClearAnchors then activeMark:ClearAnchors() end
        activeMark:SetAnchor(LEFT, btn, LEFT, 1, 0)
        activeMark:SetCenterColor(unpack(p.activeMark))
        activeMark:SetEdgeColor(unpack(p.activeMark))
        activeMark:SetDrawLevel(2)

        local label = btn.label
        if not label then
            label = wm:CreateControl(nil, btn, CT_LABEL)
            btn.label = label
        end
        local isActive = TP.lastMechanicShown == mechName
        label:SetFont(getThemedFont("BOLD_FONT", 15))
        if label.ClearAnchors then label:ClearAnchors() end
        label:SetAnchor(TOPLEFT, btn, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, btn, BOTTOMRIGHT, isActive and -68 or -6, 0)
        if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
            label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
        end
        label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        label:SetDrawLevel(3)
        label:SetText("•  " .. mechName)

        activeMark:SetHidden(not isActive)
        if isActive then
            label:SetColor(unpack(p.activeText))
            rowBg:SetCenterColor(unpack(p.activeRow))
            rowBg:SetEdgeColor(unpack(p.activeEdge))
            self:ShowAssignmentShuffleAction(btn, function(mouseButton)
                -- Left-click preserves locks; right-click deliberately clears
                -- all locks before running the same role-aware shuffle path.
                TP.SmartShuffleMechanic(
                    currentZoneId, mechName, mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT)
            end, p)
            self:ShowAssignmentChatAction(btn, function()
                TP.PrintCurrentAssignments(currentZoneId, mechName)
            end, p)
        else
            label:SetColor(unpack(p.text))
        end

        btn:SetHandler("OnMouseEnter", function(selfBtn)
            selfBtn.label:SetColor(unpack(p.hoverText))
            selfBtn.rowBg:SetCenterColor(unpack(p.hoverRow))
            selfBtn.rowBg:SetEdgeColor(unpack(p.hoverEdge))
        end)
        btn:SetHandler("OnMouseExit", function(selfBtn)
            if TP.lastMechanicShown == selfBtn.mechName then
                selfBtn.label:SetColor(unpack(p.activeText))
                selfBtn.rowBg:SetCenterColor(unpack(p.activeRow))
                selfBtn.rowBg:SetEdgeColor(unpack(p.activeEdge))
            else
                selfBtn.label:SetColor(unpack(p.text))
                selfBtn.rowBg:SetCenterColor(unpack(p.row))
                selfBtn.rowBg:SetEdgeColor(unpack(p.rowEdge))
            end
        end)
        -- Mechanic headers are now left-click-only. Shuffle and chat actions
        -- have dedicated header icons; keeping a second header context menu
        -- would duplicate those actions and make the interaction less obvious.
        -- Position-row right-click menus remain separate and unchanged.
        btn:SetHandler("OnMouseUp", function(control, button, upInside)
            if not upInside or button ~= MOUSE_BUTTON_INDEX_LEFT then return end
            local selectedMechanic = control.mechName
            if selectedMechanic then
                TP.AssignSpecificMechanic(currentZoneId, selectedMechanic, true)
            end
        end)

        table.insert(self.buttons, btn)
        -- Keep expanded assignment labels clear of the mechanic header at all
        -- UI scales; the previous 3-unit gap let large text visually touch it.
        offsetY = offsetY + 38

        -- Every trial mechanic now follows the same expansion behavior as
        -- vLC Knot and HoF Last Boss, including unassigned @Missing slots.
        local mechanicEntries = savedZone[mechName]
        if self:ShouldExpandMechanic(mechName, savedZone) then
            local myName = zo_strformat("<<1>>", GetUnitDisplayName("player"))
            for i, entry in ipairs(mechanicEntries or {}) do
                local playerName = entry.name
                local pos = entry.position
                local positionNumber = i
                local positionName = pos

                local isOffline = false
                local isDead = false
                local unitTag = TP.GetUnitTagByName(playerName)
                if unitTag then
                    if not IsUnitOnline(unitTag) then
                        isOffline = true
                    end
                    isDead = TP.IsGroupMemberDead(unitTag)
                end

                local actualRole = playerName ~= "@Missing"
                    and TP.GetActualRoleKey(playerName, entry.assignedRole, unitTag) or nil
                if actualRole then entry.assignedRole = actualRole end
                local actualRoleLabel = actualRole and TP.GetRoleLabel(actualRole) or nil
                local requiredRole = TP.GetRequiredRoleForPosition(currentZoneId, mechName, i)
                local requiredRoleLabel = requiredRole and TP.GetRoleLabelForRoleId(requiredRole) or "DD"
                local assignmentBaseText = TP.FormatPositionAssignmentLabel(
                    playerName, pos, actualRoleLabel, requiredRoleLabel)
                if isOffline then assignmentBaseText = assignmentBaseText .. " (offline)" end
                local isLocked = entry.locked == true and playerName ~= "@Missing"
                local displayName = TP.FormatAssignmentStatusText(
                    assignmentBaseText, isDead, isLocked)

                local playerLabel = self:AcquireListControl(self.container, CT_LABEL, "builtInAssignmentLabel")
                playerLabel.tpAssignmentPlayerName = playerName ~= "@Missing" and playerName or nil
                playerLabel.tpAssignmentUnitTag = playerName ~= "@Missing" and unitTag or nil
                playerLabel.tpAssignmentBaseText = assignmentBaseText
                playerLabel.tpAssignmentIsLocked = isLocked
                playerLabel.tpAssignmentIsDead = isDead
                playerLabel.tpScrollAnchorKey = "builtin-position:" .. tostring(currentZoneId)
                    .. ":" .. tostring(mechName) .. ":" .. tostring(positionNumber)
                playerLabel.tpScrollAnchorY = offsetY
                playerLabel.tpScrollAnchorHeight = 23
                local assignmentRowHeight = 23
                playerLabel:SetFont(getThemedFont("MEDIUM_FONT", 14))
                playerLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
                playerLabel:SetAnchor(TOPLEFT, self.container, TOPLEFT, 25, offsetY)
                -- The panel grows to fit this row before ellipsis is applied.
                -- Full text remains available in the tooltip at the 2x limit.
                local desiredWidth = TP.ConfigureAssignmentRowLabel(playerLabel, displayName, 232, assignmentRowHeight)
                self:RegisterAdaptiveAssignmentLabel(playerLabel, desiredWidth, assignmentRowHeight)

                local baseColor = TP.GetAssignmentLabelColor(p, playerName, isOffline)
                playerLabel:SetColor(unpack(baseColor))

                playerLabel:SetMouseEnabled(true)
                local dragContextKey = "builtin:" .. tostring(currentZoneId) .. ":" .. tostring(mechName)
                playerLabel:SetHandler("OnMouseDown", function(control, button)
                    if button == MOUSE_BUTTON_INDEX_LEFT and playerName ~= "@Missing" then
                        self:BeginAssignmentDrag(control, dragContextKey, "builtin",
                            currentZoneId, mechName, nil, nil, positionNumber,
                            playerName, entry.locked == true)
                    end
                end)

                playerLabel:SetHandler("OnMouseUp", function(control, button, upInside)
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
                            TP.msg(string.format("Whisper not sent: %s is not currently in your group.", playerName))
                        end
                    end
                end)

                playerLabel:SetHandler("OnMouseEnter", function(control)
                    local isDropTarget = self:TrackAssignmentDragTarget(control, dragContextKey,
                        positionNumber, entry.locked == true, p, baseColor)
                    if not isDropTarget then control:SetColor(unpack(p.hoverText)) end
                end)
                playerLabel:SetHandler("OnMouseExit", function(control)
                    self:ClearAssignmentDragTarget(control, baseColor)
                    control:SetColor(unpack(baseColor))
                end)

                table.insert(self.buttons, playerLabel)
                offsetY = offsetY + 23
            end
            offsetY = offsetY + 5

        end

    end

    -- Keep the footer attached to the fixed main window, not the content
    -- container. The latter grows/shrinks as mechanics expand and can move the
    -- selector toward the middle when the panel scale changes.
    -- Every theme uses the same subtle, one-pixel footer divider above the trial selector.
    local sepBottom = self:AcquireListControl(self.window, CT_TEXTURE, "builtInFooterDivider")
    -- A plain CT_TEXTURE (no baked-in divider artwork) renders as a solid tintable line.
    -- Use zoneText so the line exactly matches the Trial name below it in every theme.
    sepBottom:SetDimensions(142, 1)
    sepBottom:SetColor(unpack(p.zoneText))
    sepBottom:SetDrawLevel(2)
    sepBottom:SetMouseEnabled(false)
    sepBottom:SetAnchor(BOTTOM, self.window, BOTTOM, 0, -31)
    self.footerDivider = sepBottom
    table.insert(self.buttons, sepBottom)

    local trialSelector = self:AcquireListControl(self.window, CT_BUTTON, "builtInTrialSelector")
    trialSelector:SetDimensions(236, 24)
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
    -- The selected trial in the footer is intentionally bold for quick scanning.
    -- No text shadow is used so the stronger face remains crisp in Light themes.
    if trialLabel.ClearAnchors then trialLabel:ClearAnchors() end
    trialLabel:SetFont(getThemedFont("BOLD_FONT", 14))
    -- Keep the indicator inline with the trial name, matching the compact footer.
    trialLabel:SetText(zoneName .. "   v")
    trialLabel:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    trialLabel:SetAnchorFill(trialSelector)
    trialLabel:SetColor(unpack(p.zoneText))
    trialLabel:SetDrawLevel(3)

    self.trialSelector = trialSelector
    self.trialLabel = trialLabel
    self.trialArrow = nil

    trialSelector:SetHandler("OnMouseEnter", function()
        trialLabel:SetColor(unpack(p.hoverText))
        if self.footerDivider then self.footerDivider:SetColor(unpack(p.hoverText)) end
    end)
    trialSelector:SetHandler("OnMouseExit", function()
        trialLabel:SetColor(unpack(p.zoneText))
        if self.footerDivider then self.footerDivider:SetColor(unpack(p.zoneText)) end
    end)
    -- Use the same reliable left-button release event as the mechanic rows.
    trialSelector:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        self:ShowTrialDropdown(trialSelector)
    end)
    table.insert(self.buttons, trialSelector)

    self.contentHeight = offsetY + 40
    self.container:SetDimensions(260, self.contentHeight)
    self.window:SetDimensions(280, offsetY + 80)
    self:ApplyAdaptivePanelWidth()
    -- Footer controls are recreated with the mechanic rows, so reapply alpha
    -- after each rebuild (they are anchored to the window, not the container).
    self:ApplyOpacity()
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
    if self.panelEnabled and self.window and not self.window:IsHidden() then return true end
    local currentZoneId = self:ResolveSelectionForOpen()
    if not currentZoneId or not TP.IsSupportedTrialZone(currentZoneId) then
        return false
    end
    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()
    self:ApplyOpacity()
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
        TP.msg("No supported trial could be selected.")
        return
    end

    if not self.window then self:Create() end
    self.panelEnabled = true
    SCENE_MANAGER:SetInUIMode(true)
    self:RegisterFragment()
    self:PopulateMechanicList()
    self:ApplyOpacity()
    self.window:SetHidden(false)
    if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
    if TP.ScheduleGroupRefresh then TP.ScheduleGroupRefresh() end
end
