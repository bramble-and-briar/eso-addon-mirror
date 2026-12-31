-- TrialPositions_UI_AssignmentRows.lua
-- Shared assignment row formatting, incremental status refresh and death indicators.

local TP = TrialPositions
local UI = TP.UI

-- Shared presentation for built-in, custom and incremental assignment rows.
-- The model and the handlers are still owned by their respective modules.
function UI:UpdateAssignmentLabel(label, assignment, name, position, requiredRoleLabel,
    palette, font, rowHeight, compactRoleLabels, forceColor)
    local unitTag, actualRole, isOffline, isDead =
        TP.GetAssignmentPlayerStatus(name, assignment.assignedRole)
    if actualRole then assignment.assignedRole = actualRole end
    local actualRoleLabel = actualRole and TP.GetRoleLabel(actualRole) or nil
    local playerName = name ~= "@Missing" and name or nil
    local isLocked = assignment.locked == true and name ~= "@Missing"
    local baseColor = TP.GetAssignmentLabelColor(palette, name, isOffline)
    local changed = label.tpAssignmentPlayerName ~= playerName
        or label.tpAssignmentUnitTag ~= unitTag
        or label.tpAssignmentPositionName ~= position
        or label.tpAssignmentActualRoleLabel ~= actualRoleLabel
        or label.tpAssignmentRequiredRoleLabel ~= requiredRoleLabel
        or label.tpAssignmentIsOffline ~= isOffline
        or label.tpAssignmentIsDead ~= isDead
        or label.tpAssignmentIsLocked ~= isLocked
    if not forceColor and not changed and label.tpCurrentDesiredWidth
        and label.tpMeasuredText == label.tpFullAssignmentText
        and label.tpListFont == font and label.tpMeasureHeight == rowHeight
        and label.tpMeasureScale == (GetUIGlobalScale and GetUIGlobalScale() or 1) then
        return label.tpCurrentDesiredWidth, baseColor, false
    end
    local signalColor = (name == "@Missing" or isOffline or isDead)
        and TP.GetAssignmentSignalColor(palette) or nil
    local baseText = TP.FormatPositionAssignmentLabel(
        name, position, actualRoleLabel, requiredRoleLabel, signalColor, compactRoleLabels)
    local text = TP.FormatAssignmentStatusText(
        baseText, isOffline, isDead, isLocked, signalColor, palette.lockedText)
    changed = changed or label.tpFullAssignmentText ~= text
    label.tpAssignmentPlayerName = playerName
    label.tpAssignmentUnitTag = unitTag
    label.tpAssignmentBaseText = baseText
    label.tpAssignmentPositionName = position
    label.tpAssignmentActualRoleLabel = actualRoleLabel
    label.tpAssignmentRequiredRoleLabel = requiredRoleLabel
    label.tpAssignmentIsOffline = isOffline
    label.tpAssignmentIsLocked = isLocked
    label.tpAssignmentIsDead = isDead
    local desiredWidth = TP.ConfigureAssignmentRowLabel(label, text, 232, rowHeight, font)
    label.tpCurrentDesiredWidth = desiredWidth
    if forceColor or changed then label:SetColor(unpack(baseColor)) end
    return desiredWidth, baseColor, changed
end

-- Only use the fast path if the currently rendered list still matches the
-- active assignment exactly. Structural changes and transient interaction
-- states use the original full render path.
function UI:RefreshAssignmentRows(kind, targetId, targetName, assignments)
    if not self.panelEnabled or not self.window or self.window:IsHidden()
        or self.activeTab ~= "builtIn" or self.lastRenderedListView ~= "myAssignments"
        or self.assignmentDrag or self.assignmentChatTooltipOpen or not self.frameLayout
        or type(assignments) ~= "table" then return false end
    for _, popup in ipairs({"themedMenu", "playerAssignmentMenu", "trialDropdown"}) do
        local control = self[popup]
        if control and not control:IsHidden() then return false end
    end
    local labels = self.assignmentRowLabels
    if not labels or #labels == 0 or #labels ~= #assignments then return false end
    local palette = self:GetPalette()
    local mechanic, model
    if kind == "custom" then
        model = TP.Custom and TP.Custom.Model
        mechanic = model and model.findMechanic(targetId, targetName)
        if not mechanic then return false end
    elseif kind ~= "builtIn" then return false end

    -- Validate every row before touching any of them (no partial updates on fallback).
    for i, label in ipairs(labels) do
        local row, assignment = label.tpBinding, assignments[i]
        if not row or type(assignment) ~= "table" or not label.tpListFont
            or not label.tpLayoutHeight then return false end
        if kind == "builtIn" then
            local requiredRole = TP.GetRequiredRoleForPosition(targetId, targetName, i)
            if row.currentZoneId ~= targetId or row.mechName ~= targetName
                or row.positionNumber ~= i or row.positionName ~= assignment.position
                or row.p ~= palette or type(assignment.name) ~= "string"
                or label.tpAssignmentRequiredRoleLabel ~= (TP.GetRoleLabelForRoleId(requiredRole) or "DD") then
                return false
            end
        else
            local definition = mechanic.positions[i]
            if not definition or row.readOnly or row.trialKey ~= targetId
                or row.mechanicId ~= targetName or row.slotIndex ~= i
                or row.mechanic ~= mechanic or row.definition ~= definition
                or row.positionName ~= definition.name or row.palette ~= palette
                or row.requiredRoleName ~= model.ROLE_LABELS[model.normalizeRequiredRole(definition.role)] then
                return false
            end
        end
    end

    local requiredWidth = 232
    for i, label in ipairs(labels) do
        local binding, assignment = label.tpBinding, assignments[i]
        local name, position = assignment.name or "@Missing", binding.positionName
        local oldWidth = label:GetWidth()
        local width, baseColor = self:UpdateAssignmentLabel(label, assignment, name, position,
            label.tpAssignmentRequiredRoleLabel, palette, label.tpListFont, label.tpLayoutHeight, true, false)
        -- Measuring changed text temporarily widens the label. Restore it even
        -- if the panel will not need to change dimensions.
        if label:GetWidth() ~= oldWidth then label:SetDimensions(oldWidth, label.tpLayoutHeight) end
        requiredWidth = math.max(requiredWidth, width)
        if kind == "builtIn" then
            binding.playerName, binding.entry = name, assignment
        else
            binding.assignedName, binding.assignment = name, assignment
        end
        binding.baseColor = baseColor
    end
    local last = self.frameLayout
    local scale = GetUIGlobalScale and GetUIGlobalScale() or 1
    local rootWidth = GuiRoot and GuiRoot.GetWidth and GuiRoot:GetWidth() or 1920
    local rootHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 1080
    if requiredWidth ~= self.assignmentRequiredLabelWidth or scale ~= last.scale
        or rootWidth ~= last.rootWidth or rootHeight ~= last.rootHeight then
        self.assignmentRequiredLabelWidth = requiredWidth
        self:ApplyAdaptivePanelWidth()
    end
    return true
end

function UI:RefreshDeathIndicator(unitTag, eventIsDead)
    if type(self.buttons) ~= "table" then return false end

    local eventName = TP.NormalizeName(GetUnitDisplayName(unitTag))
    local changed = false
    for _, control in ipairs(self.assignmentRowLabels or self.buttons) do
        if control and control.tpAssignmentPlayerName and control.tpAssignmentBaseText
            and (control.tpAssignmentUnitTag == unitTag
                or control.tpAssignmentPlayerName == eventName) then

            if control.tpAssignmentIsDead ~= eventIsDead then
                local palette = self:GetPalette()
                local isOffline = control.tpAssignmentIsOffline == true
                local signalColor = (isOffline or eventIsDead)
                    and TP.GetAssignmentSignalColor(palette) or nil
                local baseText = TP.FormatPositionAssignmentLabel(
                    control.tpAssignmentPlayerName,
                    control.tpAssignmentPositionName,
                    control.tpAssignmentActualRoleLabel,
                    control.tpAssignmentRequiredRoleLabel,
                    signalColor, true)
                local text = TP.FormatAssignmentStatusText(
                    baseText, isOffline, eventIsDead, control.tpAssignmentIsLocked,
                    signalColor, palette.lockedText)
                control.tpAssignmentBaseText = baseText
                control.tpAssignmentIsDead = eventIsDead
                if control.tpListFont and control.tpLayoutHeight then
                    local oldWidth = control:GetWidth()
                    control.tpCurrentDesiredWidth = TP.ConfigureAssignmentRowLabel(control,
                        text, 232, control.tpLayoutHeight, control.tpListFont)
                    if control:GetWidth() ~= oldWidth then
                        control:SetDimensions(oldWidth, control.tpLayoutHeight)
                    end
                else
                    control.tpFullAssignmentText = text
                    control:SetText(text)
                end
                changed = true
            end
        end
    end
    if changed then
        -- A status suffix can change the width without changing the roster.
        local requiredWidth = 232
        for _, label in ipairs(self.assignmentRowLabels or {}) do
            requiredWidth = math.max(requiredWidth, label.tpCurrentDesiredWidth or 232)
        end
        if requiredWidth ~= self.assignmentRequiredLabelWidth then
            self.assignmentRequiredLabelWidth = requiredWidth
            self:ApplyAdaptivePanelWidth()
        end
    end
    return changed
end

