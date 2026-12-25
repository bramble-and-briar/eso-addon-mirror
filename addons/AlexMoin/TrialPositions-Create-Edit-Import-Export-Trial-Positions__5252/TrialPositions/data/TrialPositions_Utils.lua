-- TrialPositions_Utils.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

-- Stable diagnostic identities are project-owned. Message class, wording and
-- colour are presentation metadata and never form part of the identifier.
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
        message = "You cannot change a locked position. Unlock it and try again.",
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
    -- User-approved, high-contrast status colors. Only the short class label
    -- is colored; the message body keeps ESO's normal chat color.
    INFO = "4A76F0",    -- Clear royal blue, distinct from whisper cyan.
    SUCCESS = "39D001", -- Vivid green from the supplied reference swatch.
    WARNING = "FF6326", -- Vivid Flame Orange, selected as a generic UI color.
    ERROR = "D98282",   -- Muted rose.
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
    -- ESO uses | to introduce chat markup. Status text must never allow a
    -- dynamic player/theme/mechanic name to inject colour or link markup.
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
    -- Keep the add-on prefix, message body and diagnostic ID in ESO's normal
    -- chat colour. Colour only the short category label, then reset immediately.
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

-- Pass nil as the first argument for ordinary validation prompts that do not
-- need a support identifier. Coded warnings use a stable registry entry.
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

-- Shared explanation for intentional role protection during drag-and-drop.
-- Explicit right-click Assign/Replace actions remain role-agnostic by design.
function TP.NotifyDragRoleProtection()
    return TP.NotifyWarning("TP-ASSIGN-003")
end

-- Shared input sanitizer used by custom assignments and theme settings.
-- Removes control characters and pipe delimiters and optionally enforces a
-- maximum byte length, keeping validation consistent across both features.
function TP.TrimText(value, maxLength)
    value = tostring(value or "")
    value = value:gsub("[%c]", " "):gsub("|", "")
    value = value:gsub("^%s+", ""):gsub("%s+$", "")
    if maxLength and #value > maxLength then
        -- ESO Lua strings are UTF-8 byte sequences. Keep the existing byte
        -- limit, but never cut a multi-byte character in the middle.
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


-- ESO uses the pipe character to introduce chat markup (colors, links and
-- textures). Assignment announcements must therefore contain plain text only.
-- A Unicode bullet separates entries. It is ordinary text (unlike ESO's pipe
-- markup introducer), and keeps assignment announcements visually distinct.
local CHAT_ASSIGNMENT_SEPARATOR = " • "

local function sanitizeChatField(value)
    local text = TP.TrimText(value or "")
    -- Keep embedded separators out of fields so names/labels cannot create
    -- ambiguous extra entries in the formatted announcement.
    text = text:gsub("|", ""):gsub(";", ","):gsub("%s*•%s*", ", "):gsub("%s+", " ")
    return (text:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Keep every assignment announcement in one compact, readable format.
-- Chat output intentionally includes only player names and positions; role
-- details remain visible in the add-on UI. Optional section metadata is kept
-- inline, e.g. "Positions: DOME: @Player -> Exit.R; INTERRUPT: @Player -> Exit.L".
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

-- ESO chat input accepts up to 350 characters per message. Keep messages
-- intact whenever they fit; oversized assignment announcements are split
-- only between entries. Continuation chunks repeat their active section label.
local TP_CHAT_MAX_CHARS = 350
local TP_CHAT_SEQUENCE_EVENT = "TrialPositionsChatSequence"
local pendingChatSequence = nil

local function utf8CharacterCount(value)
    local count = 0
    for index = 1, #value do
        local byte = string.byte(value, index)
        -- Count UTF-8 leading bytes, not continuation bytes.
        if byte < 128 or byte >= 192 then count = count + 1 end
    end
    return count
end

local function trimChatToken(value)
    return (tostring(value or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function splitSectionToken(token)
    -- Section labels are defined by the add-on, and assignments always begin
    -- with an @display-name. This avoids mistaking colons inside positions for
    -- section boundaries.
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
    -- Use a plain-string search: Lua patterns operate on bytes here, so a
    -- UTF-8 bullet must not be placed inside a character class such as [^•].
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
        -- Never split inside a player name or position label.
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

    -- Do not corrupt a single oversized assignment. Normal add-on input limits
    -- keep this defensive path unreachable for ordinary group assignments.
    for _, chunk in ipairs(chunks) do
        if utf8CharacterCount(chunk) > maxChars then
            return { message }
        end
    end
    return #chunks > 0 and chunks or { message }
end

function TP.CancelPendingChatSequence()
    pendingChatSequence = nil
    EVENT_MANAGER:UnregisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
end

local function isLocalChatMessage(fromName, fromDisplayName)
    local displayName = GetDisplayName()
    local characterName = GetUnitName("player")
    return (displayName and (fromDisplayName == displayName or fromName == displayName))
        or (characterName and fromName == characterName)
end

local function onTrialPositionsChatMessage(eventCode, messageType, fromName, text, isFromCustomerService, fromDisplayName)
    local sequence = pendingChatSequence
    if not sequence or not isLocalChatMessage(fromName, fromDisplayName) then return end

    local expectedText = sequence.chunks[sequence.index]
    if messageType ~= sequence.channel or tostring(text or "") ~= expectedText then
        -- The user edited/cancelled the prepared part or sent something else.
        -- Do not let a later unrelated message advance the sequence.
        TP.CancelPendingChatSequence()
        return
    end

    if sequence.index >= #sequence.chunks then
        TP.CancelPendingChatSequence()
        return
    end

    sequence.index = sequence.index + 1
    local nextText = sequence.chunks[sequence.index]
    -- This only prefills the next part. ESO still requires the player to press
    -- Enter for every individual chat message; the add-on never sends it.
    StartChatInput(nextText, sequence.channel, sequence.target)
end

function TP.StartChatMessage(message, channel, target)
    -- This helper is for plain-text assignment announcements, never rich ESO
    -- chat markup. Sanitize again at the final input boundary as a safeguard.
    message = TP.TrimText(message or "")
    TP.CancelPendingChatSequence()

    local chunks = TP.SplitChatMessage(message)
    if #chunks <= 1 then
        StartChatInput(message, channel, target)
        return true
    end

    -- Continuation uses ESO's built-in chat-message event.
    pendingChatSequence = {
        chunks = chunks,
        index = 1,
        channel = channel,
        target = target,
    }
    EVENT_MANAGER:RegisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, onTrialPositionsChatMessage)
    StartChatInput(chunks[1], channel, target)
    return true
end

-- Shared whisper path for a single-player assignment. Keeping this beside the
-- formatter ensures every outgoing assignment uses the same plain-text format.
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

-- Read group roles through ESO's documented selected-role API. All modules
-- use this wrapper so transient unit states and missing role data are handled
-- consistently; deprecated role functions are not called directly.
local function readGroupMemberRole(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    -- GetGroupUnitTagByIndex supplies roster-backed unit tags. Query the
    -- selected role even when DoesUnitExist temporarily reports false; dead
    -- or transitioning group members must remain manually assignable.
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

-- Inline status colors are applied only to the account name and its status
-- markers. Position, role and other row text keep the normal player-text color.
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

-- Keep transient status text and its semantic colors identical for built-in
-- and custom assignment rows. Callers pass state, never preformatted markup.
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

-- Missing, offline and dead all use the same signal color. The independent
-- legacy offlineText SavedVariables value is deliberately ignored, so changing
-- the Missing player override updates every affected assignment immediately.
function TP.GetAssignmentSignalColor(palette)
    if type(palette) ~= "table" then return {1, 1, 1, 1} end
    return palette.missingText or palette.text or {1, 1, 1, 1}
end

-- Row text stays neutral; only the account name and status markers use the
-- signal color returned above. The extra arguments remain accepted for callers
-- from older integrations but no longer tint the complete row.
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

-- A shared group snapshot avoids repeated roster and role scans when several
-- mechanics refresh together. The main event coordinator invalidates it on
-- every group-state event before the next refresh.
function TP.InvalidateGroupSnapshot()
    groupSnapshot = nil
end

-- Keep the local selected role authoritative, including an explicit invalid
-- role. The known flag distinguishes "not initialized yet" from "no role".
function TP.SetPreferredPlayerRole(roleId)
    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or nil
    local changed = not preferredPlayerRoleKnown or preferredPlayerRole ~= normalizedRole
    preferredPlayerRole = normalizedRole
    preferredPlayerRoleKnown = true

    -- A direct local-role update is newer and more authoritative than a
    -- temporary group-unit fallback for this same character. Retire only local
    -- fallbacks; pending role events for other group members remain intact.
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

-- EVENT_GROUP_MEMBER_ROLE_CHANGED already includes the new role. Cache that
-- authoritative value by account display name so a temporarily stale
-- GetGroupMemberSelectedRole result cannot undo the just-received change.
function TP.SetGroupMemberRoleOverride(unitTag, roleId)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end

    local normalizedRole = (roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL
        or roleId == LFG_ROLE_DPS) and roleId or false
    local displayName = GetUnitDisplayName(unitTag)

    -- Some roster transitions briefly expose the unit tag before its account
    -- display name is readable. Retain the event's role by unit tag as a
    -- short-lived fallback instead of discarding ESO's authoritative payload.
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

    -- This name-resolvable role event is newer than any pending event stored
    -- against the same unit tag. Clear that older fallback before saving the
    -- stable account-name value, otherwise GetGroupSnapshot could apply the
    -- stale unit-tag value first and overwrite the newer role.
    local clearedPendingFallback = groupRoleOverridesByUnitTag[unitTag] ~= nil
    groupRoleOverridesByUnitTag[unitTag] = nil

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    if unitTag == "player" or name == playerDisplayName then
        -- The documented group-role event is authoritative for the local
        -- player's in-group role and updates the same preferred-role state.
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

-- A unit-tag-only override is valid only for the current roster identity. A
-- join/leave event can reuse group unit tags, so discard unresolved fallbacks
-- while retaining already-resolved account-name overrides for other members.
function TP.ClearUnresolvedGroupRoleOverrides()
    local changed = false
    for unitTag, override in pairs(groupRoleOverridesByUnitTag) do
        -- Keep a fallback when its character identity is known; the snapshot
        -- verifies that identity before using it. Discard only anonymous tags
        -- because those cannot be proven safe after roster slots are reused.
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
        -- Account-name availability can precede character-name availability.
        -- Keep the role pending until the unit tag can be verified against the
        -- character identity captured with the original event.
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

-- Preserve the original group order within each tier. Unknown connection
-- state is not treated as offline; only an explicit false is demoted.
local function buildOnlineFirst(source)
    local ordered = {}
    for _, member in ipairs(source) do
        if member.isOnline ~= false then
            ordered[#ordered + 1] = member
        end
    end
    for _, member in ipairs(source) do
        if member.isOnline == false then
            ordered[#ordered + 1] = member
        end
    end
    return ordered
end

function TP.GetGroupSnapshot()
    if groupSnapshot then return groupSnapshot end

    local snapshot = {
        players = {},
        -- Stable online-first views are used only when filling vacancies.
        -- The canonical roster arrays remain in ESO group order for display,
        -- manual selection and deliberate shuffle operations.
        onlineFirstPlayers = {},
        byName = {},
        byUnitTag = {},
        byRole = {
            [LFG_ROLE_TANK] = {},
            [LFG_ROLE_HEAL] = {},
            [LFG_ROLE_DPS] = {},
        },
        byRoleOnlineFirst = {
            [LFG_ROLE_TANK] = {},
            [LFG_ROLE_HEAL] = {},
            [LFG_ROLE_DPS] = {},
        },
    }

    local playerDisplayName = TP.NormalizeName(GetDisplayName())
    local groupSize = GetGroupSize()
    for groupIndex = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(groupIndex)
        -- The group roster is authoritative. Do not discard a roster entry
        -- solely because DoesUnitExist is temporarily false (for example
        -- during death/rez or unit refresh transitions). Guard the name read
        -- because group indices may contain gaps or transient unit tags.
        if type(unitTag) == "string" and unitTag ~= "" then
            local displayName = GetUnitDisplayName(unitTag)
            local name = displayName and TP.NormalizeName(displayName) or nil
            if name and name ~= "" then
                local roleId = readGroupMemberRole(unitTag)
                -- A newer unit-tag event takes precedence over an older
                -- account-name override when the display name was temporarily
                -- unavailable at event time.
                local unitTagFallback = groupRoleOverridesByUnitTag[unitTag]
                if type(unitTagFallback) == "table" and unitTagFallback.characterName then
                    local currentCharacterName = TP.NormalizeName(GetUnitName(unitTag))
                    if not currentCharacterName then
                        -- Do not apply a unit-tag fallback until ESO exposes the
                        -- character identity that was recorded with the event.
                        -- Reused unit tags must never transfer a role to another player.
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
                        -- The ESO role query has caught up. Retire the event
                        -- override and let the live API remain authoritative.
                        groupRoleOverrides[name] = nil
                        groupRoleOverridesByUnitTag[unitTag] = nil
                    else
                        roleId = eventRoleId
                        if usedUnitTagFallback then
                            -- Promote to the stable account identity once the
                            -- roster exposes it, then retire the unit tag.
                            groupRoleOverrides[name] = eventRole
                            groupRoleOverridesByUnitTag[unitTag] = nil
                        end
                    end
                end
                if preferredPlayerRoleKnown and name == playerDisplayName then
                    if usedUnitTagFallback and eventRole ~= nil then
                        -- If the local player's group unit tag became
                        -- name-resolvable only after the event, let that
                        -- authoritative event initialize the local cache too.
                        preferredPlayerRole = eventRole or nil
                    end
                    roleId = preferredPlayerRole
                end
                -- Connection state and death are independent ESO states. A
                -- dead-but-online player remains in the online priority tier;
                -- only IsUnitOnline(unitTag) == false marks an offline member.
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
    -- Always resolve through the shared snapshot first so event-supplied roles
    -- and explicit unknown-role values are respected by every caller, even
    -- when this helper is the first role lookup after an ESO role event.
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

-- Manual assignment intentionally includes every roster member, regardless
-- of selected role or death state. Automatic role-based filling still uses
-- the role-specific snapshot buckets; this list is only for explicit choices.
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
                -- Death can change without a role/roster event, so refresh it
                -- when the picker opens instead of storing it in the snapshot.
                isDead = TP.IsGroupMemberDead(member.unitTag),
            }
        end
    end

    return candidates
end

-- Role labels shown beside assigned players must describe the player's actual
-- ESO group role, never the role required by the destination slot. Callers that
-- already resolved a roster unit tag can pass it to avoid a second name lookup.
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

-- Assignment labels grow with their content before ellipsis is used. The main
-- panel keeps a compact 280-unit baseline and grows only as long labels require.
-- The maximum is 480 UI units; at that limit, long text is safely ellipsized.
local ASSIGNMENT_ROW_BASE_WIDTH = 232
local ASSIGNMENT_ROW_MAX_WIDTH = 432

function TP.GetAdaptivePanelDimensions(requiredLabelWidth)
    requiredLabelWidth = tonumber(requiredLabelWidth) or ASSIGNMENT_ROW_BASE_WIDTH
    local panelWidth = math.max(280, math.min(480, math.ceil(requiredLabelWidth + 48)))
    local contentWidth = panelWidth - 16
    local rowLabelWidth = math.max(ASSIGNMENT_ROW_BASE_WIDTH, contentWidth - 24)
    return panelWidth, contentWidth, rowLabelWidth
end

function TP.ConfigureAssignmentRowLabel(label, text, width, height)
    if not label then return ASSIGNMENT_ROW_BASE_WIDTH end

    local baseWidth = tonumber(width) or ASSIGNMENT_ROW_BASE_WIDTH
    local rowHeight = tonumber(height) or 21
    label.tpFullAssignmentText = tostring(text or "")

    if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    if label.SetText then label:SetText(label.tpFullAssignmentText) end

    -- Measure the entire one-line string, not only its currently visible part.
    -- A temporarily generous width makes GetTextWidth() return the full extent.
    local measuredWidth
    if label.SetDimensions then label:SetDimensions(4096, rowHeight) end
    if type(label.GetTextWidth) == "function" then
        local value = label:GetTextWidth()
        if type(value) == "number" and value > 0 then
            measuredWidth = value
        end
    end
    -- Some ESO label implementations expose GetStringWidth instead. That API
    -- reports physical pixels, so convert it to UI units when possible.
    if not measuredWidth and type(label.GetStringWidth) == "function" then
        local value = label:GetStringWidth(label.tpFullAssignmentText)
        if type(value) == "number" and value > 0 then
            local globalScale = GetUIGlobalScale()
            if type(globalScale) ~= "number" or globalScale <= 0 then globalScale = 1 end
            measuredWidth = value / globalScale
        end
    end
    -- Conservative fallback for test environments or unusual UI label controls.
    if not measuredWidth then
        measuredWidth = #label.tpFullAssignmentText * 7.5
    end

    local desiredWidth = math.ceil(math.max(baseWidth, measuredWidth + 8))
    desiredWidth = math.min(ASSIGNMENT_ROW_MAX_WIDTH, desiredWidth)
    if label.SetDimensions then label:SetDimensions(desiredWidth, rowHeight) end
    return desiredWidth
end

-- Keep assignment rows consistent across built-in and custom mechanics.
-- Show the player's name first and the actual role immediately after it;
-- the required role of the destination slot remains after the position.
-- Built-in mechanics default unconfigured slots to DD. Custom assignments may
-- explicitly require Any, which remains distinct from DD in the slot label.
function TP.FormatPositionAssignmentLabel(playerName, positionName, actualRoleLabel, requiredRoleLabel, signalColor)
    playerName = tostring(playerName or "@Missing")
    local isMissing = playerName == "@Missing"
    positionName = tostring(positionName or "?")
    requiredRoleLabel = tostring(requiredRoleLabel or "DD")
    if requiredRoleLabel == "" then requiredRoleLabel = "DD" end

    if isMissing then
        -- A genuinely unassigned slot is missing in its entirety: color the
        -- account placeholder, arrow, destination and required-slot suffix.
        local fullLine = string.format("%s -> %s [%s slot]",
            playerName, positionName, requiredRoleLabel)
        return colorAssignmentText(fullLine, signalColor)
    end

    -- An assigned player who is offline/dead is a different state: only the
    -- account name is signaled here. FormatAssignmentStatusText colors the
    -- matching (offline)/(dead) marker; role and destination stay neutral.
    local roleLabel = actualRoleLabel and tostring(actualRoleLabel) ~= ""
        and tostring(actualRoleLabel) or "Role unknown"
    playerName = colorAssignmentText(playerName, signalColor)
    return string.format("%s [%s] -> %s [%s slot]",
        playerName, roleLabel, positionName, requiredRoleLabel)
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

-- Trial selection helpers. The alphabetically first supported trial is the
-- fallback for a fresh profile or an invalid saved selection. Once a trial
-- has been selected or visited, the UI keeps that selection outside trials.
function TP.GetSortedTrialZones()
    local trials = {}

    for _, trial in ipairs(TP.TRIALS or {}) do
        local rawName = GetZoneNameById(trial.zoneId)
        local displayName = rawName

        if type(displayName) ~= "string" or displayName == "" then
            displayName = trial.name
        end

        displayName = zo_strformat("<<C:1>>", displayName)

        table.insert(trials, {
            trialId = trial.id,
            zoneId = trial.zoneId,
            name = displayName,
        })
    end

    table.sort(trials, function(left, right)
        local leftName = string.lower(left.name)
        local rightName = string.lower(right.name)

        if leftName == rightName then
            return left.zoneId < right.zoneId
        end

        return leftName < rightName
    end)

    return trials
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
