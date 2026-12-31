-- TrialPositions_Chat.lua
-- Chat formatting, drafts and split-message confirmation lifecycle.

local TP = TrialPositions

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
local TP_CHAT_CONFIRM_TIMEOUT = "TrialPositionsChatConfirmTimeout"
local CHAT_CONFIRM_GRACE_MS = 30000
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

local function cancelConfirmationTimeout(sequence)
    if sequence and sequence.awaitingConfirmation then
        sequence.awaitingConfirmation = false
        sequence.confirmationToken = nil
        EVENT_MANAGER:UnregisterForUpdate(TP_CHAT_CONFIRM_TIMEOUT)
    end
end

function TP.CancelPendingChatSequence()
    assignmentDraft = nil
    local sequence = pendingChatSequence
    if not sequence then return end
    cancelConfirmationTimeout(sequence)
    pendingChatSequence = nil
    EVENT_MANAGER:UnregisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL)
end

local function isLocalChatMessage(sequence, fromName, fromDisplayName)
    return (sequence.displayName and (fromDisplayName == sequence.displayName or fromName == sequence.displayName))
        or (sequence.characterName and fromName == sequence.characterName)
end

local function getChatEntry()
    local chat = ZO_GetChatSystem and ZO_GetChatSystem() or CHAT_SYSTEM
    return chat and chat.textEntry, chat and chat.currentChannel
end

local watchedEdit
-- Each native chat system owns a persistent edit control. Keep the one-time
-- hooks for the UI session; no weak-table runtime behavior is required.
local hookedEdits = {}
local function watchDraftEntry(entry)
    local edit = entry.GetEditControl and entry:GetEditControl()
    if not edit or not ZO_PostHookHandler then return end
    watchedEdit = edit
    if hookedEdits[edit] then return end
    hookedEdits[edit] = true
    -- Clearing, cancelling or submitting ends the draft. Losing focus alone does not.
    ZO_PostHookHandler(edit, "OnTextChanged", function(control)
        if control ~= watchedEdit then return end
        local sequence = pendingChatSequence
        if not assignmentDraft and not sequence then return end
        local text = control:GetText()
        if text == "" then
            assignmentDraft = nil
            -- Enter also clears the input, so keep the listener briefly for
            -- a delayed server echo instead of cancelling a valid split send.
            if sequence and not sequence.awaitingConfirmation then
                sequence.awaitingConfirmation = true
                local token = {}
                sequence.confirmationToken = token
                EVENT_MANAGER:RegisterForUpdate(TP_CHAT_CONFIRM_TIMEOUT, CHAT_CONFIRM_GRACE_MS, function()
                    if pendingChatSequence == sequence and sequence.awaitingConfirmation
                        and sequence.confirmationToken == token then
                        sequence.awaitingConfirmation = false
                        sequence.confirmationToken = nil
                        TP.CancelPendingChatSequence()
                    end
                end, true)
            end
        elseif sequence and sequence.awaitingConfirmation then
            if text == sequence.chunks[sequence.index] then
                -- The previous draft was restored, so no timeout is needed yet.
                cancelConfirmationTimeout(sequence)
            else
                -- A new message must never be replaced by an old confirmation.
                TP.CancelPendingChatSequence()
            end
        end
    end)
end

local function onTrialPositionsChatMessage(eventCode, messageType, fromName, text, isFromCustomerService, fromDisplayName)
    local sequence = pendingChatSequence
    if not sequence or not isLocalChatMessage(sequence, fromName, fromDisplayName) then return end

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
    cancelConfirmationTimeout(sequence)
    sequence.index = sequence.index + 1
    local nextText = sequence.chunks[sequence.index]

    StartChatInput(nextText, sequence.channel, sequence.target)
end

local function prepareChatMessage(message, channel, target, trialKey, mechanicKey, entry)
    TP.CancelPendingChatSequence()
    local chunks = TP.SplitChatMessage(TP.TrimText(message or ""))
    local newSequence
    if #chunks > 1 then
        newSequence = {
            chunks = chunks,
            index = 1,
            channel = channel,
            target = target,
            displayName = GetDisplayName(),
            characterName = GetUnitName("player"),
        }
    end
    if entry then
        if entry:GetText() ~= chunks[1] then entry:SetText(chunks[1]) end
    else
        StartChatInput(chunks[1], channel, target)
    end
    -- Preparing input can fire text-change hooks synchronously. Arm only after
    -- the text is set, so those hooks cannot cancel our new sequence.
    pendingChatSequence = newSequence
    if newSequence then
        EVENT_MANAGER:RegisterForEvent(TP_CHAT_SEQUENCE_EVENT, EVENT_CHAT_MESSAGE_CHANNEL, onTrialPositionsChatMessage)
    end
    local active, activeChannel = getChatEntry()
    if active and active.GetText and activeChannel == channel and active:GetText() == chunks[1] then
        if pendingChatSequence or (trialKey and mechanicKey and channel == CHAT_CHANNEL_PARTY) then
            watchDraftEntry(active)
        end
        if trialKey and mechanicKey and channel == CHAT_CHANNEL_PARTY then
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
    TP.CancelPendingChatSequence()
    local textEntry = CHAT_SYSTEM and CHAT_SYSTEM.textEntry

    if textEntry then
        textEntry:Close(false)
        return true
    end

    return clearFallbackChatControl(_G.ZO_ChatWindowTextEntryEditBox)
end

-- Open ESO's regular mail-compose scene with the add-on author prefilled.
