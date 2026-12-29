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

local CHAT_ASSIGNMENT_SEPARATOR = " • "

local function sanitizeChatField(value)
    local text = TP.TrimText(value or "")


    text = text:gsub("|", ""):gsub(";", ","):gsub("%s*•%s*", ", "):gsub("%s+", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

function TP.FormatPositions(assignments)
    if type(assignments) ~= "table" then return "Positions:" end

    local parts = {}
    local currentSection = nil
    for _, assignment in ipairs(assignments) do
        assignment = type(assignment) == "table" and assignment or {}

        local section = sanitizeChatField(assignment.section)
        if section == "" then section = nil end

        local name = sanitizeChatField(assignment.name or assignment.playerName or "@Missing")
        if name == "" then name = "@Missing" end
        if name ~= "@Missing" and string.sub(name, 1, 1) ~= "@" then
            name = "@" .. name
        end

        local position = sanitizeChatField(assignment.chatPosition or assignment.position or "?")
        if position == "" then position = "?" end

        local token = string.format("%s -> %s", name, position)
        if section and section ~= currentSection then
            token = section .. ": " .. token
        end
        currentSection = section
        parts[#parts + 1] = token
    end

    if #parts == 0 then return "Positions:" end
    return "Positions: " .. table.concat(parts, CHAT_ASSIGNMENT_SEPARATOR)
end

local TP_CHAT_MAX_CHARS = 350
local TP_CHAT_SEQUENCE_EVENT = "TrialPositionsChatSequence"
local pendingChatSequence = nil
local assignmentDraft

local function utf8CharacterCount(value)
    local count = 0
    for index = 1, #value do
        local byte = string.byte(value, index)

        if byte < 128 or byte >= 192 then count = count + 1 end
    end
    return count
end

local function trimChatToken(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function splitSectionToken(token)

    local section, assignment = token:match("^([^:]+):%s+(@.+)$")
    if section and assignment then return section, assignment end
    return nil, token
end

function TP.SplitChatMessage(message, maxChars)
    message = tostring(message or "")
    maxChars = math.max(1, math.floor(tonumber(maxChars) or TP_CHAT_MAX_CHARS))
    if utf8CharacterCount(message) <= maxChars then
        return { message }
    end

    local body = message:match("^Positions:%s*(.*)$")
    if not body or body == "" then return { message } end

    local tokens = {}


    local cursor = 1
    while cursor <= #body do
        local separatorStart, separatorEnd = body:find(CHAT_ASSIGNMENT_SEPARATOR, cursor, true)
        local tokenEnd = separatorStart and (separatorStart - 1) or #body
        local token = trimChatToken(body:sub(cursor, tokenEnd))
        if token ~= "" then tokens[#tokens + 1] = token end
        if not separatorStart then break end
        cursor = separatorEnd + 1
    end
    if #tokens < 2 then

        return { message }
    end

    local chunks = {}
    local currentChunk = "Positions:"
    local currentSection = nil

    for _, token in ipairs(tokens) do
        local section, assignment = splitSectionToken(token)
        local activeSection = section or currentSection
        local formattedToken = section and (section .. ": " .. assignment) or assignment
        local separator = currentChunk == "Positions:" and " " or CHAT_ASSIGNMENT_SEPARATOR
        local candidate = currentChunk .. separator .. formattedToken

        if utf8CharacterCount(candidate) <= maxChars then
            currentChunk = candidate
            if section then currentSection = section end
        else
            if currentChunk ~= "Positions:" then
                chunks[#chunks + 1] = currentChunk
            end
            local context = activeSection and (" " .. activeSection .. ": ") or " "
            currentChunk = "Positions:" .. context .. assignment
            if section then currentSection = section end
        end
    end

    if currentChunk ~= "Positions:" then
        chunks[#chunks + 1] = currentChunk
    end

    for _, chunk in ipairs(chunks) do
        if utf8CharacterCount(chunk) > maxChars then
            return { message }
        end
    end
    return #chunks > 0 and chunks or { message }
end

function TP.CancelPendingChatSequence()
    assignmentDraft = nil
    pendingChatSequence = nil
    EVENT_MANAGER:UnregisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
end

local function isLocalChatMessage(fromName, fromDisplayName)
    local displayName = GetDisplayName()
    local characterName = GetUnitName("player")
    return (displayName and (fromDisplayName == displayName or fromName == displayName))
        or (characterName and fromName == characterName)
end

local function getChatEntry()
    local chat = ZO_GetChatSystem and ZO_GetChatSystem() or CHAT_SYSTEM
    return chat and chat.textEntry, chat and chat.currentChannel
end

local watchedEdit
local function watchDraftEntry(entry)
    local edit = entry.GetEditControl and entry:GetEditControl()
    if not edit or not ZO_PostHookHandler then return end
    if watchedEdit == edit then return end
    watchedEdit = edit
    -- Clearing, cancelling or submitting ends the draft. Losing focus alone does not.
    ZO_PostHookHandler(edit, "OnTextChanged", function(control)
        if assignmentDraft and control == watchedEdit and control:GetText() == "" then
            assignmentDraft = nil
        end
    end)
end

local function onTrialPositionsChatMessage(eventCode, messageType, fromName, text, isFromCustomerService, fromDisplayName)
    local sequence = pendingChatSequence
    if not sequence or not isLocalChatMessage(fromName, fromDisplayName) then return end

    local expectedText = sequence.chunks[sequence.index]
    if messageType ~= sequence.channel or tostring(text or "") ~= expectedText then


        TP.CancelPendingChatSequence()
        return
    end

    if sequence.index >= #sequence.chunks then
        TP.CancelPendingChatSequence()
        return
    end

    local entry, channel = getChatEntry()
    local current = entry and entry.GetText and entry:GetText()
    if channel ~= sequence.channel or not current or (current ~= "" and current ~= expectedText) then
        TP.CancelPendingChatSequence()
        return
    end
    assignmentDraft = nil -- Never rewrite a partially sent assignment.
    sequence.index = sequence.index + 1
    local nextText = sequence.chunks[sequence.index]


    StartChatInput(nextText, sequence.channel, sequence.target)
end

local function prepareChatMessage(message, channel, target, trialKey, mechanicKey, entry)
    TP.CancelPendingChatSequence()
    local chunks = TP.SplitChatMessage(TP.TrimText(message or ""))
    if #chunks > 1 then
        pendingChatSequence = {
            chunks = chunks,
            index = 1,
            channel = channel,
            target = target,
        }
        EVENT_MANAGER:RegisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, onTrialPositionsChatMessage)
    end
    if entry then
        if entry:GetText() ~= chunks[1] then entry:SetText(chunks[1]) end
    else
        StartChatInput(chunks[1], channel, target)
    end
    if trialKey and mechanicKey and channel == CHAT_CHANNEL_PARTY then
        local active, activeChannel = getChatEntry()
        if active and active.GetText and activeChannel == channel and active:GetText() == chunks[1] then
            watchDraftEntry(active)
            assignmentDraft = {trial = trialKey, mechanic = mechanicKey, message = message, entry = active}
        end
    end
    return true
end

function TP.StartChatMessage(message, channel, target, trialKey, mechanicKey)
    return prepareChatMessage(message, channel, target, trialKey, mechanicKey)
end

function TP.RefreshAssignmentDraft(trialKey, mechanicKey, rows)
    local draft = assignmentDraft
    if not draft or draft.trial ~= trialKey or draft.mechanic ~= mechanicKey then return end
    local entry, channel = getChatEntry()
    if entry ~= draft.entry or channel ~= CHAT_CHANNEL_PARTY
        or not entry.SetText or entry:GetText() == "" then
        TP.CancelPendingChatSequence()
        return
    end
    local message = TP.FormatPositions(rows)
    if message == draft.message then return end
    prepareChatMessage(message, CHAT_CHANNEL_PARTY, nil, trialKey, mechanicKey, entry)
end

function TP.StartWhisperAssignment(playerName, positionName)
    local targetName = sanitizeChatField(playerName)
    if targetName == "" then return false end

    TP.CancelPendingChatSequence()
    local message = string.format("/w %s %s", targetName, TP.FormatPositions({
        {name = targetName, position = positionName or "?"},
    }))
    StartChatInput(message)
    return true
end

function TP.NormalizeName(name)
    return name and zo_strformat("<<1>>", name) or nil
end

local function readGroupMemberRole(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    local roleId = GetGroupMemberSelectedRole(unitTag)
    if roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL or roleId == LFG_ROLE_DPS then
        return roleId
    end
    return nil
end

function TP.IsGroupMemberDead(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return false end
    return IsUnitDead(unitTag) == true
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

local groupSnapshot
local preferredPlayerRole
local preferredPlayerRoleKnown = false
local groupRoleOverrides = {}
local groupRoleOverridesByUnitTag = {}
local ROLE_KEY_BY_ID = {
    [LFG_ROLE_TANK] = "tank",
    [LFG_ROLE_HEAL] = "healer",
    [LFG_ROLE_DPS] = "dps",
}

function TP.InvalidateGroupSnapshot()
    groupSnapshot = nil
end

-- The local selected role remains authoritative, even when unset.

function TP.SetPreferredPlayerRole(roleId)
    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or nil
    local changed = not preferredPlayerRoleKnown or preferredPlayerRole ~= normalizedRole
    preferredPlayerRole = normalizedRole
    preferredPlayerRoleKnown = true

    -- A direct local role update supersedes pending unit-tag overrides.


    local localCharacterName = TP.NormalizeName(GetUnitName("player"))
    for unitTag, fallback in pairs(groupRoleOverridesByUnitTag) do
        if unitTag == "player"
            or (localCharacterName and type(fallback) == "table"
                and fallback.characterName == localCharacterName) then
            groupRoleOverridesByUnitTag[unitTag] = nil
            changed = true
        end
    end

    if changed then TP.InvalidateGroupSnapshot() end
    return changed
end


-- Store event-provided roles by account name until the live API catches up.

function TP.SetGroupMemberRoleOverride(unitTag, roleId)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or false
    local displayName = GetUnitDisplayName(unitTag)

    -- Keep a temporary unit-tag fallback until the account name is available.
    if type(displayName) ~= "string" or displayName == "" then
        local characterName = TP.NormalizeName(GetUnitName(unitTag))
        local localCharacterName = TP.NormalizeName(GetUnitName("player"))
        if unitTag == "player"
            or (characterName and localCharacterName and characterName == localCharacterName) then
            return TP.SetPreferredPlayerRole(roleId)
        end
        local existing = groupRoleOverridesByUnitTag[unitTag]
        if existing and existing.role == normalizedRole
            and existing.characterName == characterName then
            return false
        end
        groupRoleOverridesByUnitTag[unitTag] = {
            role = normalizedRole,
            characterName = characterName,
        }
        TP.InvalidateGroupSnapshot()
        return true
    end

    local name = TP.NormalizeName(displayName)
    if type(name) ~= "string" or name == "" then return nil end

    local clearedPendingFallback = groupRoleOverridesByUnitTag[unitTag] ~= nil
    groupRoleOverridesByUnitTag[unitTag] = nil

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    if unitTag == "player" or name == playerDisplayName then
        -- Use the group-role event to update the local preferred role.

        return TP.SetPreferredPlayerRole(roleId)
    end

    if groupRoleOverrides[name] == normalizedRole then
        if clearedPendingFallback then TP.InvalidateGroupSnapshot() end
        return clearedPendingFallback
    end
    groupRoleOverrides[name] = normalizedRole
    TP.InvalidateGroupSnapshot()
    return true
end

function TP.ClearUnresolvedGroupRoleOverrides()
    local changed = false
    for unitTag, override in pairs(groupRoleOverridesByUnitTag) do

        if type(override) ~= "table" or not override.characterName then
            groupRoleOverridesByUnitTag[unitTag] = nil
            changed = true
        end
    end
    if changed then TP.InvalidateGroupSnapshot() end
end

function TP.ResolveGroupMemberRoleOverride(unitTag, accountName)
    if type(unitTag) ~= "string" or unitTag == ""
        or type(accountName) ~= "string" or accountName == "" then
        return false
    end

    local fallback = groupRoleOverridesByUnitTag[unitTag]
    if type(fallback) ~= "table" then return false end

    local currentCharacterName = TP.NormalizeName(GetUnitName(unitTag))
    if fallback.characterName then

        if not currentCharacterName then return false end
        if fallback.characterName ~= currentCharacterName then
            groupRoleOverridesByUnitTag[unitTag] = nil
            TP.InvalidateGroupSnapshot()
            return false
        end
    end

    local eventRole = fallback.role
    local normalizedName = TP.NormalizeName(accountName)
    if type(normalizedName) ~= "string" or normalizedName == "" then return false end

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    if unitTag == "player" or normalizedName == playerDisplayName then
        groupRoleOverridesByUnitTag[unitTag] = nil
        TP.SetPreferredPlayerRole(eventRole or nil)
    else
        groupRoleOverrides[normalizedName] = eventRole
        groupRoleOverridesByUnitTag[unitTag] = nil
        TP.InvalidateGroupSnapshot()
    end
    return true
end

function TP.ClearGroupMemberRoleOverride(displayName, characterName)
    local changed = false
    if type(displayName) == "string" and displayName ~= "" then
        local name = TP.NormalizeName(displayName)
        if groupRoleOverrides[name] ~= nil then
            groupRoleOverrides[name] = nil
            changed = true
        end
    end
    if type(characterName) == "string" and characterName ~= "" then
        local name = TP.NormalizeName(characterName)
        if groupRoleOverrides[name] ~= nil then
            groupRoleOverrides[name] = nil
            changed = true
        end
        for unitTag, fallback in pairs(groupRoleOverridesByUnitTag) do
            if type(fallback) == "table" and fallback.characterName == name then
                groupRoleOverridesByUnitTag[unitTag] = nil
                changed = true
            end
        end
    end
    if changed then TP.InvalidateGroupSnapshot() end
    return changed
end

function TP.ClearGroupRoleOverrides()
    groupRoleOverrides = {}
    groupRoleOverridesByUnitTag = {}
    TP.InvalidateGroupSnapshot()
end

local function buildOnlineFirst(source)

    local first_offline
    for i, member in ipairs(source) do
        if member.isOnline == false then
            first_offline = first_offline or i
        elseif first_offline then

            local result = {}
            for j = 1, first_offline - 1 do result[j] = source[j] end
            for j = i, #source do
                if source[j].isOnline ~= false then result[#result + 1] = source[j] end
            end
            for j = first_offline, #source do
                if source[j].isOnline == false then result[#result + 1] = source[j] end
            end
            return result
        end
    end
    return source
end

-- Shared roster snapshot for assignment logic and UI rendering. Treat returned tables as read-only.
function TP.GetGroupSnapshot()
    if groupSnapshot then return groupSnapshot end

    local snapshot = {
        players = {},

        onlineFirstPlayers = nil,
        byName = {},
        byUnitTag = {},
        byRole = {
            [LFG_ROLE_TANK] = {},
            [LFG_ROLE_HEAL] = {},
            [LFG_ROLE_DPS] = {},
        },
        byRoleOnlineFirst = {},
    }

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    local groupSize = GetGroupSize()
    for groupIndex = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(groupIndex)
        -- Use roster membership rather than filtering by unit availability.

        if type(unitTag) == "string" and unitTag ~= "" then
            local displayName = GetUnitDisplayName(unitTag)
            local name = displayName and TP.NormalizeName(displayName) or nil
            if name and name ~= "" then
                local roleId = readGroupMemberRole(unitTag)

                local unitTagFallback = groupRoleOverridesByUnitTag[unitTag]
                if type(unitTagFallback) == "table" and unitTagFallback.characterName then
                    local currentCharacterName = TP.NormalizeName(GetUnitName(unitTag))
                    if not currentCharacterName then

                        unitTagFallback = nil
                    elseif currentCharacterName ~= unitTagFallback.characterName then
                        groupRoleOverridesByUnitTag[unitTag] = nil
                        unitTagFallback = nil
                    end
                end
                local eventRole
                if unitTagFallback ~= nil then
                    eventRole = unitTagFallback.role
                end
                local usedUnitTagFallback = unitTagFallback ~= nil
                if not usedUnitTagFallback then
                    eventRole = groupRoleOverrides[name]
                end
                if eventRole ~= nil then
                    local eventRoleId = eventRole or nil
                    if roleId == eventRoleId then

                        -- Discard the override once the live API agrees.
                        groupRoleOverrides[name] = nil
                        groupRoleOverridesByUnitTag[unitTag] = nil
                    else
                        roleId = eventRoleId
                        if usedUnitTagFallback then


                            groupRoleOverrides[name] = eventRole
                            groupRoleOverridesByUnitTag[unitTag] = nil
                        end
                    end
                end
                if preferredPlayerRoleKnown and name == playerDisplayName then
                    if usedUnitTagFallback and eventRole ~= nil then


                        -- Apply the pending event role to the local cache as well.
                        preferredPlayerRole = eventRole or nil
                    end
                    roleId = preferredPlayerRole
                end

                local isOnline = IsUnitOnline(unitTag)
                local player = {
                    name = name,
                    role = roleId and ROLE_KEY_BY_ID[roleId] or nil,
                    roleId = roleId,
                    unitTag = unitTag,
                    isOnline = isOnline,
                }
                snapshot.players[#snapshot.players + 1] = player
                snapshot.byName[name] = player
                snapshot.byUnitTag[unitTag] = player
                if roleId and snapshot.byRole[roleId] then
                    snapshot.byRole[roleId][#snapshot.byRole[roleId] + 1] = player
                end
            end
        end
    end

    snapshot.onlineFirstPlayers = buildOnlineFirst(snapshot.players)
    for roleId, members in pairs(snapshot.byRole) do
        snapshot.byRoleOnlineFirst[roleId] = buildOnlineFirst(members)
    end

    groupSnapshot = snapshot
    return snapshot
end

function TP.GetGroupMemberRole(unitTag)

    local player = TP.GetGroupSnapshot().byUnitTag[unitTag]
    if player then return player.roleId end
    return readGroupMemberRole(unitTag)
end

function TP.GetUnitTagByName(name)
    if not name then return nil end
    local normalizedName = TP.NormalizeName(name)
    local player = TP.GetGroupSnapshot().byName[normalizedName]
    return player and player.unitTag or nil
end

function TP.GetManualAssignmentCandidates(excludeName)
    local excluded = excludeName and TP.NormalizeName(excludeName) or nil
    local candidates = {}
    local snapshot = TP.GetGroupSnapshot()

    for _, member in ipairs(snapshot.players) do
        if member.name and member.name ~= excluded then
            candidates[#candidates + 1] = {
                name = member.name,
                roleId = member.roleId,
                roleLabel = TP.GetRoleLabelForRoleId(member.roleId) or "Role unknown",


                isDead = TP.IsGroupMemberDead(member.unitTag),
            }
        end
    end

    return candidates
end

local ROLE_LABEL_BY_KEY = { tank = "Tank", healer = "Healer", dps = "DD" }

function TP.GetActualRoleKey(playerName, savedRole, unitTag)
    if playerName and playerName ~= "@Missing" then
        unitTag = unitTag or TP.GetUnitTagByName(playerName)
        if unitTag then
            local roleId = TP.GetGroupMemberRole(unitTag)
            local liveRole = ROLE_KEY_BY_ID[roleId]
            if liveRole then return liveRole end
        end
    end
    if type(savedRole) == "number" then return ROLE_KEY_BY_ID[savedRole] end
    if ROLE_LABEL_BY_KEY[savedRole] then return savedRole end
    return nil
end

function TP.GetRoleLabel(roleKey)
    return ROLE_LABEL_BY_KEY[roleKey]
end

function TP.GetRoleLabelForRoleId(roleId)
    local roleKey = ROLE_KEY_BY_ID[roleId]
    return roleKey and ROLE_LABEL_BY_KEY[roleKey] or nil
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

function TP.IsUnitDPS(unitTag)
    return TP.GetGroupMemberRole(unitTag) == LFG_ROLE_DPS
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
