-- TrialPositions_Utils.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

function TP.msg(text)
    d(string.format("[TP] %s", tostring(text)))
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


-- Keep every assignment announcement in one compact, readable format.
-- Chat output intentionally includes only the player name and position; role
-- requirements and actual ESO roles remain available in the add-on UI, but are
-- omitted from chat because group members already know their own roles.
-- Optional per-assignment section metadata creates grouped chat output such as:
-- Positions: Dome: | @Player -> Exit.R | ... | Interrupt: | @Player -> Exit.L
function TP.FormatPositions(assignments)
    if type(assignments) ~= "table" then return "Positions: |" end

    local parts = {}
    local currentSection = nil
    for _, assignment in ipairs(assignments) do
        local section = assignment.section
        if section and section ~= currentSection then
            table.insert(parts, tostring(section) .. ":")
        end
        currentSection = section

        local name = tostring(assignment.name or assignment.playerName or "@Missing")
        if name ~= "@Missing" and string.sub(name, 1, 1) ~= "@" then
            name = "@" .. name
        end
        local position = tostring(assignment.chatPosition or assignment.position or "?")
        table.insert(parts, string.format("%s -> %s", name, position))
    end

    if #parts == 0 then return "Positions: |" end
    if assignments[1] and assignments[1].section then
        return "Positions: " .. table.concat(parts, " | ") .. " |"
    end
    return "Positions: | " .. table.concat(parts, " | ") .. " |"
end

-- ESO chat input accepts up to 350 characters per message. Keep messages
-- intact whenever they fit; only split oversized assignment announcements.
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

local function isChatSectionToken(value)
    return value:match("^[%w%s%-%_&%(%)%.]+:$") ~= nil and value:find("->", 1, true) == nil
end

-- Splits formatted Positions output only at assignment/section delimiters.
-- Each follow-up chunk repeats its context, but no artificial 1/3 labels.
function TP.SplitChatMessage(message, maxChars)
    message = tostring(message or "")
    maxChars = tonumber(maxChars) or TP_CHAT_MAX_CHARS
    if utf8CharacterCount(message) <= maxChars then
        return { message }
    end
    -- Reserve room for the required trailing delimiter on every split part.
    local chunkLimit = math.max(1, maxChars - 2)

    local tokens = {}
    for token in message:gmatch("([^|]+)") do
        tokens[#tokens + 1] = trimChatToken(token)
    end
    if #tokens < 2 then
        -- Current assignment formats always have delimiters between positions.
        -- If a future format violates that assumption, do not split names or
        -- position labels blindly; return the original rather than corrupt it.
        return { message }
    end

    local firstToken = tokens[1]
    local currentSection = firstToken:match("^Positions:%s*(.-):$")
    if currentSection == "" then currentSection = nil end
    local currentChunk = firstToken
    local chunks = {}

    for index = 2, #tokens do
        local token = tokens[index]
        if token ~= "" then
            local isSection = isChatSectionToken(token)
            local candidate = currentChunk .. " | " .. token
            if utf8CharacterCount(candidate) <= chunkLimit then
                currentChunk = candidate
                if isSection then currentSection = token:sub(1, -2) end
            else
                chunks[#chunks + 1] = currentChunk .. " |"
                if isSection then
                    currentSection = token:sub(1, -2)
                    currentChunk = "Positions: " .. token
                else
                    local context = currentSection and (" " .. currentSection .. ":") or ""
                    currentChunk = "Positions:" .. context .. " | " .. token
                end
            end
        end
    end

    if currentChunk ~= "" then chunks[#chunks + 1] = currentChunk .. " |" end

    -- Guard against a single oversized position token. Add-on inputs cap player
    -- and position names well below the limit, so this is only a defensive path.
    for _, chunk in ipairs(chunks) do
        if utf8CharacterCount(chunk) > maxChars then
            return { message }
        end
    end
    return chunks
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
    message = tostring(message or "")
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

function TP.NormalizeName(name)
    return name and zo_strformat("<<1>>", name) or nil
end

-- Read group roles through ESO's documented selected-role API. All modules
-- use this wrapper so transient unit states and missing role data are handled
-- consistently; deprecated role functions are not called directly.
local function readGroupMemberRole(unitTag)
    if type(unitTag) ~= "string" or unitTag == "" then return nil end
    if type(GetGroupMemberSelectedRole) ~= "function" then return nil end

    -- GetGroupUnitTagByIndex supplies roster-backed unit tags. Query the
    -- selected role even when DoesUnitExist temporarily reports false; dead
    -- or transitioning group members must remain manually assignable.
    local ok, roleId = pcall(GetGroupMemberSelectedRole, unitTag)
    if not ok then return nil end
    if roleId == LFG_ROLE_TANK or roleId == LFG_ROLE_HEAL or roleId == LFG_ROLE_DPS then
        return roleId
    end
    return nil
end

local function readGroupMemberBoolean(apiFunction, unitTag)
    if type(apiFunction) ~= "function" then return false end
    local ok, value = pcall(apiFunction, unitTag)
    return ok and value == true or false
end

local groupSnapshot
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

function TP.GetGroupSnapshot()
    if groupSnapshot then return groupSnapshot end

    local snapshot = {
        players = {},
        byName = {},
        byUnitTag = {},
        byRole = {
            [LFG_ROLE_TANK] = {},
            [LFG_ROLE_HEAL] = {},
            [LFG_ROLE_DPS] = {},
        },
    }

    local groupSize = GetGroupSize()
    for groupIndex = 1, groupSize do
        local unitTag = GetGroupUnitTagByIndex(groupIndex)
        -- The group roster is authoritative. Do not discard a roster entry
        -- solely because DoesUnitExist is temporarily false (for example
        -- during death/rez or unit refresh transitions). Guard the name read
        -- because group indices may contain gaps or transient unit tags.
        if type(unitTag) == "string" and unitTag ~= "" then
            local nameOk, displayName = false, nil
            if type(GetUnitDisplayName) == "function" then
                nameOk, displayName = pcall(GetUnitDisplayName, unitTag)
            end
            local name = nameOk and displayName and TP.NormalizeName(displayName) or nil
            if name and name ~= "" then
                local roleId = readGroupMemberRole(unitTag)
                local player = {
                    name = name,
                    role = roleId and ROLE_KEY_BY_ID[roleId] or nil,
                    roleId = roleId,
                    unitTag = unitTag,
                    groupIndex = groupIndex,
                    isDead = readGroupMemberBoolean(IsUnitDead, unitTag),
                    isOnline = readGroupMemberBoolean(IsUnitOnline, unitTag),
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

    groupSnapshot = snapshot
    return snapshot
end

function TP.GetGroupMemberRole(unitTag)
    local player = groupSnapshot and groupSnapshot.byUnitTag[unitTag]
    if player and player.roleId then return player.roleId end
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
                unitTag = member.unitTag,
                -- Death and online state can change without a role/roster
                -- event, so refresh these flags when a picker is opened.
                isDead = readGroupMemberBoolean(IsUnitDead, member.unitTag),
                isOnline = readGroupMemberBoolean(IsUnitOnline, member.unitTag),
                groupIndex = member.groupIndex,
            }
        end
    end

    return candidates
end

-- Role labels shown beside assigned players must describe the player's actual
-- ESO group role, never the role required by the destination slot.
local ROLE_LABEL_BY_KEY = { tank = "Tank", healer = "Healer", dps = "DD" }

function TP.GetActualRoleKey(playerName, savedRole)
    if playerName and playerName ~= "@Missing" then
        local unitTag = TP.GetUnitTagByName(playerName)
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
-- panel may expand to at most twice its normal width (280 -> 560 UI units).
-- At that limit, long text is ellipsized and remains available in a tooltip.
local ASSIGNMENT_ROW_BASE_WIDTH = 232
local ASSIGNMENT_ROW_MAX_WIDTH = 512

function TP.GetAdaptivePanelDimensions(requiredLabelWidth)
    requiredLabelWidth = tonumber(requiredLabelWidth) or ASSIGNMENT_ROW_BASE_WIDTH
    local panelWidth = math.max(280, math.min(560, math.ceil(requiredLabelWidth + 48)))
    local contentWidth = panelWidth - 20
    local rowLabelWidth = math.max(ASSIGNMENT_ROW_BASE_WIDTH, contentWidth - 28)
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
    label.tpDesiredAssignmentWidth = desiredWidth
    if label.SetDimensions then label:SetDimensions(desiredWidth, rowHeight) end
    return desiredWidth
end

function TP.ShowAssignmentRowTooltip(label)
    if not label or not label.tpFullAssignmentText then return end
    local shouldShow = #label.tpFullAssignmentText > 32
    if label.WasTruncated then
        shouldShow = label:WasTruncated()
    end
    if not shouldShow then return end
    if type(InitializeTooltip) == "function" and type(SetTooltipText) == "function"
        and InformationTooltip then
        InitializeTooltip(InformationTooltip, label, TOPLEFT, 0, 0, TOPRIGHT)
        SetTooltipText(InformationTooltip, label.tpFullAssignmentText)
        if InformationTooltipTopLevel and InformationTooltipTopLevel.BringWindowToTop then
            InformationTooltipTopLevel:BringWindowToTop()
        end
    end
end

function TP.HideAssignmentRowTooltip()
    if InformationTooltip and type(ClearTooltip) == "function" then
        ClearTooltip(InformationTooltip)
    end
end


-- Keep assignment rows consistent across built-in and custom mechanics.
-- The player's actual group role is shown beside their name, while the
-- required role of the destination slot is always shown after the position.
-- Built-in mechanics display their required role from Core.lua (unconfigured
-- built-in slots are DD). Custom assignments may explicitly require Any; keep
-- that distinct from DD when formatting the destination slot label.
function TP.FormatPositionAssignmentLabel(playerName, positionName, actualRoleLabel, requiredRoleLabel)
    playerName = tostring(playerName or "@Missing")
    positionName = tostring(positionName or "?")
    requiredRoleLabel = tostring(requiredRoleLabel or "DD")
    if requiredRoleLabel == "" then requiredRoleLabel = "DD" end

    if actualRoleLabel and actualRoleLabel ~= "" then
        return string.format("%s [%s] -> %s [%s slot]", playerName,
            tostring(actualRoleLabel), positionName, requiredRoleLabel)
    end
    return string.format("%s -> %s [%s slot]", playerName, positionName, requiredRoleLabel)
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

-- Trial selection helpers. Outside a supported trial, start with the
-- alphabetically first supported trial. Players can still choose any trial
-- manually from the footer selector.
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
