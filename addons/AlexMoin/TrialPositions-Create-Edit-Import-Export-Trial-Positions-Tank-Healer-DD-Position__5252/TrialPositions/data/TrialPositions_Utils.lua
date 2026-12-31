-- TrialPositions_Utils.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

local DIAGNOSTIC_REGISTRY = {
    ["TP-ASSIGN-001"] = {
        class = "WARNING",
        title = "Assignment no longer available",
        message = "The change was not made. Refresh the assignment and try again.",
        area = "ASSIGN",
        status = "active",
    },
    ["TP-ASSIGN-002"] = {
        class = "WARNING",
        title = "Position is locked",
        message = "Unlock the position to use this action, or drag to a matching role.",
        area = "ASSIGN",
        status = "active",
    },
    ["TP-ASSIGN-003"] = {
        class = "WARNING",
        title = "Role does not match",
        message = "This player cannot be moved to that position. Use Assign/Replace to move them anyway.",
        area = "ASSIGN",
        status = "active",
    },
    ["TP-ASSIGN-004"] = {
        class = "ERROR",
        title = "Role-based assignment failed",
        message = "TrialPositions could not assign players to this mechanic. Refresh the assignment and try again. If the problem continues, send the error code at the end of this message to the add-on author.",
        area = "ASSIGN",
        status = "active",
    },
    ["TP-GROUP-001"] = {
        class = "WARNING",
        title = "Player not found",
        message = "The selected player is not in your group. Select a current group member and try again.",
        area = "GROUP",
        status = "active",
    },
    ["TP-GROUP-002"] = {
        class = "WARNING",
        title = "Player left the group",
        message = "The assignment was not changed. Refresh your group and try again.",
        area = "GROUP",
        status = "active",
    },
    ["TP-CUSTOM-001"] = {
        class = "ERROR",
        title = "Custom assignment editor unavailable",
        message = "TrialPositions could not open the editor. Close and reopen it. If the problem continues, reload the user interface and report the error code at the end of this message.",
        area = "CUSTOM",
        status = "active",
    },
    ["TP-CUSTOM-002"] = {
        class = "ERROR",
        title = "Export list unavailable",
        message = "TrialPositions could not open the list. Close and reopen it. If the problem continues, reload the user interface and report the error code at the end of this message.",
        area = "CUSTOM",
        status = "active",
    },
    ["TP-CUSTOM-003"] = {
        class = "ERROR",
        title = "Bin unavailable",
        message = "The Bin could not be opened. Close and reopen it. If the problem continues, reload the user interface and report the error code at the end of this message.",
        area = "CUSTOM",
        status = "active",
    },
    ["TP-CUSTOM-004"] = {
        class = "ERROR",
        title = "Organize list unavailable",
        message = "TrialPositions could not open the list. Close and reopen it. If the problem continues, reload the user interface and report the error code at the end of this message.",
        area = "CUSTOM",
        status = "active",
    },
    ["TP-CUSTOM-005"] = {
        class = "WARNING",
        title = "Custom assignment no longer available",
        message = "It was not moved to the Bin. Refresh the list and try again.",
        area = "CUSTOM",
        status = "active",
    },
    ["TP-TRANSFER-001"] = {
        class = "WARNING",
        title = "Export code is invalid",
        message = "Nothing was imported. Copy the full code again and try again.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-002"] = {
        class = "WARNING",
        title = "Export version is not supported",
        message = "This version of TrialPositions cannot read this format. Update TrialPositions, then try again.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-003"] = {
        class = "WARNING",
        title = "Group type is not supported",
        message = "Nothing was imported. Use an export from a Trial or Non-Trials group and try again.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-004"] = {
        class = "WARNING",
        title = "Legacy transfer limit warning (retired)",
        message = "This diagnostic identifier is retained for historical reference and must not be used by new notifications.",
        area = "TRANSFER",
        status = "retired",
    },
    ["TP-TRANSFER-005"] = {
        class = "ERROR",
        title = "Export could not be created",
        message = "TrialPositions could not process the assignment data. Check the assignments and try again. If the problem continues, report the error code at the end of this message.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-006"] = {
        class = "WARNING",
        title = "Destination group unavailable",
        message = "This trial or group is not available in your installed version. Update TrialPositions or use an export for a supported group.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-007"] = {
        class = "WARNING",
        title = "Import limit exceeded",
        message = "This export code is too large or contains too many assignments to import. Nothing was imported. Ask for a smaller export code and try again.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-TRANSFER-008"] = {
        class = "WARNING",
        title = "Export limit exceeded",
        message = "TrialPositions could not create one export code for these assignments. Select fewer assignments and export again.",
        area = "TRANSFER",
        status = "active",
    },
    ["TP-DATA-001"] = {
        class = "ERROR",
        title = "Built-in role is invalid",
        message = "One of TrialPositions' built-in assignments contains a role the add-on does not recognize. Reload the user interface. If the problem continues, report the error code at the end of this message.",
        area = "DATA",
        status = "active",
    },
    ["TP-DATA-002"] = {
        class = "ERROR",
        title = "Built-in role order is invalid",
        message = "One of TrialPositions' built-in assignments has an invalid role order. Reload the user interface. If the problem continues, report the error code at the end of this message.",
        area = "DATA",
        status = "active",
    },
    ["TP-DATA-003"] = {
        class = "ERROR",
        title = "Saved assignment data unavailable",
        message = "Some saved custom assignment data could not be read, so this action was not completed. Do not delete your saved data. Reload the user interface and report the error code at the end of this message if the problem continues.",
        area = "DATA",
        status = "active",
    },
    ["TP-THEME-001"] = {
        class = "WARNING",
        title = "Theme edit is still active",
        message = "Finish the current theme edit with Save or Discard before starting another theme change.",
        area = "THEME",
        status = "active",
    },
    ["TP-THEME-002"] = {
        class = "ERROR",
        title = "Appearance interface unavailable",
        message = "TrialPositions could not initialize an Appearance window. The incomplete window was discarded; reopen Appearance to retry. If the problem continues, report the error code at the end of this message.",
        area = "THEME",
        status = "active",
    },
    ["TP-UI-001"] = {
        class = "ERROR",
        title = "Feedback form unavailable",
        message = "TrialPositions could not prepare the form. You can still send feedback manually to @AlexMoin. Include the error code at the end of this message.",
        area = "UI",
        status = "active",
    },
}

local MESSAGE_CLASSES = {

    INFO = "4A76F0",
    SUCCESS = "39D001",
    WARNING = "FF6326",
    ERROR = "D98282",
}

for diagnosticId, definition in pairs(DIAGNOSTIC_REGISTRY) do
    local area = diagnosticId:match("^TP%-([A-Z]+)%-[0-9][0-9][0-9]$")
    assert(area and area == definition.area,
        "Invalid TrialPositions diagnostic identifier/area: " .. tostring(diagnosticId))
    assert(MESSAGE_CLASSES[definition.class],
        "Invalid TrialPositions diagnostic class: " .. tostring(diagnosticId))
    assert(type(definition.title) == "string" and definition.title ~= "",
        "Missing TrialPositions diagnostic title: " .. tostring(diagnosticId))
    assert(type(definition.message) == "string" and definition.message ~= "",
        "Missing TrialPositions diagnostic message: " .. tostring(diagnosticId))
    assert(definition.status == "active" or definition.status == "retired",
        "Invalid TrialPositions diagnostic status: " .. tostring(diagnosticId))
end

local function sanitizeNotificationText(value)
    local text = tostring(value or "")

    text = text:gsub("[%c|]", " "):gsub("%s+", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function emitNotification(class, message, diagnosticId, diagnosticTitle)
    local colour = MESSAGE_CLASSES[class]
    assert(colour, "Unknown TrialPositions notification class: " .. tostring(class))
    assert(type(d) == "function", "ESO chat output function d is unavailable")

    local body = sanitizeNotificationText(message)
    if diagnosticTitle then
        local title = sanitizeNotificationText(diagnosticTitle)
        assert(title ~= "", "TrialPositions diagnostic title must not be empty")
        body = title .. ": " .. body
    end
    assert(body ~= "", "TrialPositions notification text must not be empty")
    local suffix = diagnosticId and (" (" .. diagnosticId .. ")") or ""

    d(string.format("[TP] |c%s[%s]|r %s%s", colour, class, body, suffix))
    return true
end

local function getDiagnostic(diagnosticId, expectedClass)
    local definition = DIAGNOSTIC_REGISTRY[diagnosticId]
    assert(definition, "Unregistered TrialPositions diagnostic identifier: " .. tostring(diagnosticId))
    assert(definition.status == "active",
        "Retired TrialPositions diagnostic identifier cannot be emitted: " .. tostring(diagnosticId))
    assert(definition.class == expectedClass,
        "TrialPositions diagnostic class mismatch for " .. tostring(diagnosticId))
    return definition
end

function TP.NotifyInfo(message)
    return emitNotification("INFO", message)
end

function TP.NotifySuccess(message)
    return emitNotification("SUCCESS", message)
end

function TP.NotifyWarning(diagnosticId, message)
    if diagnosticId == nil then
        return emitNotification("WARNING", message)
    end
    local definition = getDiagnostic(diagnosticId, "WARNING")
    return emitNotification("WARNING", definition.message, diagnosticId, definition.title)
end

function TP.NotifyError(diagnosticId)
    local definition = getDiagnostic(diagnosticId, "ERROR")
    return emitNotification("ERROR", definition.message, diagnosticId, definition.title)
end

function TP.NotifyDragRoleProtection()
    return TP.NotifyWarning("TP-ASSIGN-003")
end

function TP.SafeIdCounter(value)
    local n = tonumber(value)
    if not n or n ~= n or n < 1 or n > 999999999999 then return 1 end
    return math.floor(n)
end

function TP.TrimText(value, maxLength)
    value = tostring(value or "")
    value = value:gsub("[%c]", " "):gsub("|", "")
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    if maxLength and #value > maxLength then

        local limit = math.max(0, math.floor(tonumber(maxLength) or 0))
        local truncated = string.sub(value, 1, limit)
        local endIndex = #truncated
        local leadIndex = endIndex
        while leadIndex > 0 do
            local byte = string.byte(truncated, leadIndex)
            if not byte or byte < 128 or byte >= 192 then break end
            leadIndex = leadIndex - 1
        end

        if leadIndex > 0 then
            local lead = string.byte(truncated, leadIndex)
            local expectedLength = 1
            if lead >= 194 and lead <= 223 then
                expectedLength = 2
            elseif lead >= 224 and lead <= 239 then
                expectedLength = 3
            elseif lead >= 240 and lead <= 244 then
                expectedLength = 4
            end
            local availableLength = endIndex - leadIndex + 1
            if expectedLength > availableLength then
                endIndex = leadIndex - 1
            end
        end
        value = string.sub(truncated, 1, endIndex)
    end
    return value
end

local function colorAssignmentText(text, color)
    text = tostring(text or "")
    if type(color) ~= "table" then return text end

    local function toHex(value)
        value = tonumber(value) or 0
        value = math.max(0, math.min(1, value))
        return string.format("%02X", math.floor(value * 255 + 0.5))
    end

    local hex = toHex(color[1]) .. toHex(color[2]) .. toHex(color[3])
    return "|c" .. hex .. text .. "|r"
end

function TP.FormatAssignmentStatusText(baseText, isOffline, isDead, isLocked, signalColor, lockedColor)
    local text = tostring(baseText or "")
    if isOffline then text = text .. " " .. colorAssignmentText("(offline)", signalColor) end
    if isDead then text = text .. " " .. colorAssignmentText("(dead)", signalColor) end
    if isLocked then
        local color = type(lockedColor) == "table" and lockedColor or {0.62, 0.68, 0.76, 1}
        text = text .. " " .. colorAssignmentText("(locked)", color)
    end
    return text
end

function TP.GetAssignmentSignalColor(palette)
    if type(palette) ~= "table" then return {1, 1, 1, 1} end
    return palette.missingText or palette.text or {1, 1, 1, 1}
end

function TP.GetAssignmentLabelColor(palette, playerName, isOffline)
    if type(palette) ~= "table" then return {1, 1, 1, 1} end
    return palette.playerText or palette.text or {1, 1, 1, 1}
end

local ASSIGNMENT_ROW_BASE_WIDTH = 232
local ASSIGNMENT_ROW_MAX_WIDTH = 432

function TP.GetAdaptivePanelDimensions(requiredLabelWidth)
    requiredLabelWidth = tonumber(requiredLabelWidth) or ASSIGNMENT_ROW_BASE_WIDTH
    local panelWidth = math.max(280, math.min(480, math.ceil(requiredLabelWidth + 48)))
    local contentWidth = panelWidth - 16
    local rowLabelWidth = math.max(ASSIGNMENT_ROW_BASE_WIDTH, contentWidth - 24)
    return panelWidth, contentWidth, rowLabelWidth
end

function TP.SetListFont(label, font)
    if label.tpListFont == font then return end
    label:SetFont(font)
    label.tpListFont = font
end

function TP.ConfigureAssignmentRowLabel(label, text, width, height, font)
    if not label then return ASSIGNMENT_ROW_BASE_WIDTH end

    local baseWidth = tonumber(width) or ASSIGNMENT_ROW_BASE_WIDTH
    local rowHeight = tonumber(height) or 21
    text = tostring(text or "")
    local scale = GetUIGlobalScale and GetUIGlobalScale() or 1

    -- Reuse text measurements only when all layout inputs still match.
    if font and label.tpListFont == font and label.tpFullAssignmentText == text
        and label.tpMeasuredText == text and label.tpMeasureScale == scale
        and label.tpMeasureHeight == rowHeight and label.tpBaseWidth == baseWidth then
        return label.tpDesiredWidth
    end
    if font then TP.SetListFont(label, font) end
    label.tpFullAssignmentText = text

    if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    if label.SetText then label:SetText(label.tpFullAssignmentText) end

    local measuredWidth
    -- Measure full text without clipping or ellipsis constraints.
    if label.SetDimensions then label:SetDimensions(4096, rowHeight) end
    if type(label.GetTextWidth) == "function" then
        local value = label:GetTextWidth()
        if type(value) == "number" and value > 0 then
            measuredWidth = value
        end
    end

    if not measuredWidth and type(label.GetStringWidth) == "function" then
        local value = label:GetStringWidth(label.tpFullAssignmentText)
        if type(value) == "number" and value > 0 then
            local globalScale = scale
            if type(globalScale) ~= "number" or globalScale <= 0 then globalScale = 1 end
            measuredWidth = value / globalScale
        end
    end
    local measuredReliably = measuredWidth ~= nil

    if not measuredWidth then
        measuredWidth = #label.tpFullAssignmentText * 7.5
    end

    local desiredWidth = math.ceil(math.max(baseWidth, measuredWidth + 8))
    desiredWidth = math.min(ASSIGNMENT_ROW_MAX_WIDTH, desiredWidth)

    -- Cache reliable measurements only; retry estimated widths later.
    label.tpMeasuredText = nil
    if font and measuredWidth > 0 and measuredReliably then
        label.tpMeasureScale, label.tpMeasureHeight = scale, rowHeight
        label.tpBaseWidth, label.tpDesiredWidth = baseWidth, desiredWidth
        label.tpMeasuredText = text
    elseif label.SetDimensions then
        label:SetDimensions(desiredWidth, rowHeight)
    end
    return desiredWidth
end

local COMPACT_ASSIGNMENT_ROLE_LABELS = {
    Tank = "T",
    Healer = "H",
    DD = "DD",
    Any = "Any",
}

function TP.FormatPositionAssignmentLabel(playerName, positionName, actualRoleLabel, requiredRoleLabel, signalColor, compactRoleLabels)
    playerName = tostring(playerName or "@Missing")
    local isMissing = playerName == "@Missing"
    positionName = tostring(positionName or "?")
    requiredRoleLabel = tostring(requiredRoleLabel or "DD")
    if requiredRoleLabel == "" then requiredRoleLabel = "DD" end

    local requiredRoleText = compactRoleLabels == true
        and (COMPACT_ASSIGNMENT_ROLE_LABELS[requiredRoleLabel] or requiredRoleLabel)
        or requiredRoleLabel .. " slot"

    if isMissing then

        local fullLine = string.format("%s -> %s [%s]",
            playerName, positionName, requiredRoleText)
        return colorAssignmentText(fullLine, signalColor)
    end

    local roleLabel = actualRoleLabel and tostring(actualRoleLabel) ~= ""
        and tostring(actualRoleLabel) or "Role unknown"
    if compactRoleLabels == true then
        roleLabel = COMPACT_ASSIGNMENT_ROLE_LABELS[roleLabel] or roleLabel
    end
    playerName = colorAssignmentText(playerName, signalColor)
    return string.format("%s [%s] -> %s [%s]",
        playerName, roleLabel, positionName, requiredRoleText)
end

-- Common text envelope for both transfer formats. Inputs have already passed
-- the caller's format-specific size/type checks. Do not normalize records here.
function TP.NormalizeTransferEnvelope(text)
    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    text = text:gsub("\194\160", " ")
    text = text:gsub("\226\128\139", "")
    text = text:gsub("^\239\187\191", "")
    text = text:gsub("^%s*```[%w_-]*%s*", "")
    text = text:gsub("%s*```%s*$", "")
    return text
end

function TP.ShuffleTable(tbl)
    for i = #tbl, 2, -1 do
        local j = math.random(i)
        tbl[i], tbl[j] = tbl[j], tbl[i]
    end
end

local trial_names, sorted_trials = {}, nil
function TP.ResetTrialNameCache()
    trial_names, sorted_trials = {}, nil
end

function TP.GetTrialDisplayName(zone_id)
    if trial_names[zone_id] then return trial_names[zone_id] end
    local trial = TP.GetTrialData(zone_id)
    if not trial then return nil end
    local raw = GetZoneNameById(zone_id)
    if type(raw) ~= "string" or raw == "" then return zo_strformat("<<C:1>>", trial.name) end
    local name = zo_strformat("<<C:1>>", raw)
    trial_names[zone_id] = name
    return name
end

local function trial_before(a, b)
    if a.sortKey == b.sortKey then return a.zoneId < b.zoneId end
    return a.sortKey < b.sortKey
end

function TP.GetSortedTrialZones()
    if sorted_trials then return sorted_trials end
    local result, complete = {}, true
    for i, trial in ipairs(TP.TRIALS) do
        local name = TP.GetTrialDisplayName(trial.zoneId)
        if not trial_names[trial.zoneId] then complete = false end
        result[i] = {trialId = trial.id, zoneId = trial.zoneId, name = name, sortKey = string.lower(name)}
    end
    table.sort(result, trial_before)
    if complete then sorted_trials = result end
    return result
end

function TP.GetAlphabeticalFirstTrialZoneId()
    local trials = TP.GetSortedTrialZones()
    return trials[1] and trials[1].zoneId or nil
end

function TP.GetCurrentPlayerTrialZoneId()
    local zoneIndex = GetUnitZoneIndex("player")
    if not zoneIndex then return nil end

    local zoneId = GetZoneId(zoneIndex)
    if TP.IsSupportedTrialZone(zoneId) then
        return zoneId
    end

    return nil
end
