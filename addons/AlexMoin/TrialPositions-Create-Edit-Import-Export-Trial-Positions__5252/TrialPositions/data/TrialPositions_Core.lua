-- TrialPositions_Core.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.SV = nil
TP.savedAssignments = nil


function TP.NormalizeAssignmentRow(row)
    if type(row.name) ~= "string" or row.name == "" or row.name == "@Missing" then
        row.name, row.assignedRole = "@Missing", nil
        row.manual, row.locked = false, false
    else
        local legacy = row.override == true
        row.manual = row.manual == true or (row.manual == nil and legacy)
        row.locked = row.manual or row.locked == true or (row.locked == nil and legacy)
    end
    row.override = nil
    return row
end

local function get_chat_metadata(sections, slotIndex, displayPosition)
    if not sections then return nil, displayPosition end
    for _, section in ipairs(sections) do
        if slotIndex >= (tonumber(section.first) or 1)
            and slotIndex <= (tonumber(section.last) or 0) then
            local chatPosition = displayPosition
            local prefix = section.prefix
            if type(prefix) == "string" and prefix ~= ""
                and string.sub(chatPosition, 1, #prefix) == prefix then
                chatPosition = string.sub(chatPosition, #prefix + 1)
            end
            return section.title, chatPosition
        end
    end
    return nil, displayPosition
end

local function ensureAssignments(zoneId, mechKey, mechPositions)
    if type(TP.savedAssignments) ~= "table" then TP.savedAssignments = {} end
    if type(TP.savedAssignments[zoneId]) ~= "table" then TP.savedAssignments[zoneId] = {} end

    local mechanicDefinition = TP.GetMechanicDefinition(zoneId, mechKey)
    local mechObjects = TP.savedAssignments[zoneId][mechKey]
    if type(mechObjects) ~= "table" then

        local legacyKey = mechanicDefinition and mechanicDefinition.legacyKey
        local legacyObjects = type(legacyKey) == "string"
            and TP.savedAssignments[zoneId][legacyKey] or nil
        if type(legacyObjects) == "table" then
            mechObjects = legacyObjects
            TP.savedAssignments[zoneId][mechKey] = mechObjects
            TP.savedAssignments[zoneId][legacyKey] = nil
        else
            mechObjects = {}
        end
    end
    for i, pos in ipairs(mechPositions) do
        local section, chatPosition = get_chat_metadata(mechanicDefinition and mechanicDefinition.chatSections, i, pos)
        local row = mechObjects[i]
        if type(row) ~= "table" then row = {}; mechObjects[i] = row end
        TP.NormalizeAssignmentRow(row)
        row.position = pos
        mechObjects[i].section = section
        mechObjects[i].chatPosition = section and chatPosition or nil
    end


    for i = #mechObjects, #mechPositions + 1, -1 do
        mechObjects[i] = nil
    end

    TP.savedAssignments[zoneId][mechKey] = mechObjects
    return mechObjects
end

local function getStoredAssignmentRow(zoneId, mechKey, positionIndex)
    local byZone = TP.savedAssignments
    local byMechanic = type(byZone) == "table" and byZone[zoneId] or nil
    local rows = type(byMechanic) == "table" and byMechanic[mechKey] or nil
    local row = type(rows) == "table" and rows[positionIndex] or nil
    return type(row) == "table" and row or nil
end

local function hasAssignedPlayer(row)
    return type(row) == "table" and type(row.name) == "string"
        and row.name ~= "" and row.name ~= "@Missing"
end

local ROLE_ID_BY_NAME = {
    tank = LFG_ROLE_TANK,
    healer = LFG_ROLE_HEAL,
    dps = LFG_ROLE_DPS,
}

local KNOT_ZONE_ID = TP.ZONE_IDS.LUCENT_CITADEL
local HOF_ZONE_ID = TP.ZONE_IDS.HALLS_OF_FABRICATION
local HOF_MECH_KEY = TP.MECHANIC_KEYS.HOF_LAST_BOSS

local roleAssignmentCache = {}

local function getRoleAssignmentData(zoneId, mechKey)
    local definition = TP.GetMechanicAssignment(zoneId, mechKey)
    if not definition then return nil end

    local zoneCache = roleAssignmentCache[zoneId]
    local cached = zoneCache and zoneCache[mechKey]
    if cached and cached.definition == definition then
        return definition, cached.roleSlots, cached.roleOrder, cached.slotRole
    end

    local roleSlots = {}
    local roleOrder = {}
    local slotRole = {}

    for roleName, slotIndexes in pairs(definition.roleSlots or {}) do
        local roleId = ROLE_ID_BY_NAME[roleName]
        if not roleId then
            TP.NotifyError("TP-DATA-001")
            return nil
        end

        roleSlots[roleId] = slotIndexes
        for _, slotIndex in ipairs(slotIndexes) do
            slotRole[slotIndex] = roleId
        end
    end

    for _, roleName in ipairs(definition.roleOrder or {}) do
        local roleId = ROLE_ID_BY_NAME[roleName]
        if not roleId or not roleSlots[roleId] then
            TP.NotifyError("TP-DATA-002")
            return nil
        end
        roleOrder[#roleOrder + 1] = roleId
    end

    zoneCache = zoneCache or {}
    roleAssignmentCache[zoneId] = zoneCache
    zoneCache[mechKey] = {
        definition = definition,
        roleSlots = roleSlots,
        roleOrder = roleOrder,
        slotRole = slotRole,
    }

    return definition, roleSlots, roleOrder, slotRole
end

function TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex)
    local _, _, _, slotRole = getRoleAssignmentData(zoneId, mechKey)
    local configuredRole = slotRole and slotRole[positionIndex] or nil

    if configuredRole == LFG_ROLE_TANK or configuredRole == LFG_ROLE_HEAL then
        return configuredRole
    end
    return LFG_ROLE_DPS
end

-- Use augmenting paths to match eligible players to unique slots.
function TP.BuildShuffleAssignmentMap(slotIndexes, candidates, previousNames, canAssign)
    if type(slotIndexes) ~= "table" or type(candidates) ~= "table"
        or type(previousNames) ~= "table" or type(canAssign) ~= "function" then
        return {}, 0
    end

    local candidatePool, candidateSeen = {}, {}
    for _, candidate in ipairs(candidates) do
        if type(candidate) == "table" and type(candidate.name) == "string"
            and candidate.name ~= "" and candidate.name ~= "@Missing"
            and not candidateSeen[candidate.name] then
            candidateSeen[candidate.name] = true
            candidatePool[#candidatePool + 1] = candidate
        end
    end
    if #candidatePool == 0 or #slotIndexes == 0 then return {}, 0 end

    local orderedSlots, preferredEdges, allEdges = {}, {}, {}
    for _, slotIndex in ipairs(slotIndexes) do
        orderedSlots[#orderedSlots + 1] = slotIndex
        local alternatives, previous = {}, {}
        local previousName = previousNames[slotIndex]
        for candidateIndex, candidate in ipairs(candidatePool) do
            if canAssign(slotIndex, candidate) then
                if candidate.name == previousName then
                    previous[#previous + 1] = candidateIndex
                else
                    alternatives[#alternatives + 1] = candidateIndex
                end
            end
        end
        TP.ShuffleTable(alternatives)
        TP.ShuffleTable(previous)
        preferredEdges[slotIndex] = alternatives
        allEdges[slotIndex] = {}
        for _, candidateIndex in ipairs(alternatives) do
            allEdges[slotIndex][#allEdges[slotIndex] + 1] = candidateIndex
        end
        for _, candidateIndex in ipairs(previous) do
            allEdges[slotIndex][#allEdges[slotIndex] + 1] = candidateIndex
        end
    end
    TP.ShuffleTable(orderedSlots)

    local candidateToSlot, slotToCandidate = {}, {}
    local function tryMatch(slotIndex, visitedCandidates, allowPrevious)
        local edges = allowPrevious and allEdges[slotIndex] or preferredEdges[slotIndex]
        for _, candidateIndex in ipairs(edges or {}) do
            if not visitedCandidates[candidateIndex] then
                visitedCandidates[candidateIndex] = true
                local previousSlot = candidateToSlot[candidateIndex]
                if not previousSlot or tryMatch(previousSlot, visitedCandidates, false) then
                    candidateToSlot[candidateIndex] = slotIndex
                    slotToCandidate[slotIndex] = candidateIndex
                    return true
                end
            end
        end
        return false
    end

    -- Prefer new assignments first; allow previous players for remaining slots.
    for _, slotIndex in ipairs(orderedSlots) do
        tryMatch(slotIndex, {}, false)
    end
    for _, slotIndex in ipairs(orderedSlots) do
        if not slotToCandidate[slotIndex] then
            tryMatch(slotIndex, {}, true)
        end
    end

    local result, assignedCount = {}, 0
    for slotIndex, candidateIndex in pairs(slotToCandidate) do
        result[slotIndex] = candidatePool[candidateIndex]
        assignedCount = assignedCount + 1
    end
    return result, assignedCount
end

local function isKnotMechanic(mechKey)
    return TP.GetMechanicAssignmentStrategy(KNOT_ZONE_ID, mechKey)
        == TP.ASSIGNMENT_STRATEGIES.KNOT
end

local function ensureKnotAssignments(mechKey)
    if not isKnotMechanic(mechKey) then return nil end

    local positions = TP.GetMechanicPositions(KNOT_ZONE_ID, mechKey)
    return positions and ensureAssignments(KNOT_ZONE_ID, mechKey, positions) or nil
end

local function saveKnotAssignments(mechKey, assignments)
    TP.savedAssignments = TP.savedAssignments or {}
    TP.savedAssignments[KNOT_ZONE_ID] = TP.savedAssignments[KNOT_ZONE_ID] or {}
    TP.savedAssignments[KNOT_ZONE_ID][mechKey] = assignments
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
end

function TP.ApplyManualAssignmentSwap(assignments, positionIndex, normalizedName)
    local target = assignments[positionIndex]
    if type(target) ~= "table" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return nil
    end

    local matchingIndices = {}
    local oldIndex
    for index, assignment in ipairs(assignments) do
        if assignment.name == normalizedName then
            matchingIndices[#matchingIndices + 1] = index
            if index == positionIndex then oldIndex = index end
        end
    end
    if not oldIndex then oldIndex = matchingIndices[1] end

    -- Validate affected locks before changing any assignments.
    if target.locked == true then
        TP.NotifyWarning("TP-ASSIGN-002")
        return nil
    end
    for _, index in ipairs(matchingIndices) do
        if index ~= positionIndex and assignments[index].locked == true then
            TP.NotifyWarning("TP-ASSIGN-002")
            return nil
        end
    end

    -- Remove duplicate occurrences only after lock validation succeeds.
    for _, index in ipairs(matchingIndices) do
        if index ~= oldIndex then
            local duplicate = assignments[index]
            duplicate.name = "@Missing"
            duplicate.assignedRole = nil
            duplicate.manual = false
            duplicate.locked = false
            duplicate.override = nil
        end
    end

    local displacedPlayerWillBeUnassigned = false
    if oldIndex == positionIndex then

        target.manual = true
        target.locked = true
    elseif oldIndex then
        local displacedName = target.name or "@Missing"
        assignments[oldIndex].name = displacedName
        assignments[oldIndex].manual = displacedName ~= "@Missing"
        assignments[oldIndex].locked = displacedName ~= "@Missing"
        target.name = normalizedName
        target.manual = true
        target.locked = true
    else
        local emptyIndex
        for index, assignment in ipairs(assignments) do
            if index ~= positionIndex and assignment.name == "@Missing" then
                emptyIndex = index
                break
            end
        end

        if emptyIndex and target.name ~= "@Missing" then
            assignments[emptyIndex].name = target.name
            assignments[emptyIndex].manual = true
            assignments[emptyIndex].locked = true
        elseif target.name ~= "@Missing" then
            displacedPlayerWillBeUnassigned = true
        end

        target.name = normalizedName
        target.manual = true
        target.locked = true
    end

    return displacedPlayerWillBeUnassigned
end

local function assignRoleBasedMechanic(zoneId, mechKey, shuffle, keepOverrides, avoidPrevious)
    local _, roleSlots, roleOrder, slotRole = getRoleAssignmentData(zoneId, mechKey)
    if not roleSlots then return nil end

    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions then return nil end

    local assignments = ensureAssignments(zoneId, mechKey, positions)
    if GetGroupSize() == 0 then
        if shuffle then
            for _, assignment in ipairs(assignments) do
                assignment.name = "@Missing"
                TP.NormalizeAssignmentRow(assignment)
            end
        elseif keepOverrides ~= true then
            for _, assignment in ipairs(assignments) do
                assignment.locked = false
                assignment.manual = false
            end
        end
        TP.savedAssignments[zoneId][mechKey] = assignments
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return assignments
    end

    local groupSnapshot = TP.GetGroupSnapshot()


    local members = shuffle and groupSnapshot.byRole or groupSnapshot.byRoleOnlineFirst

    local retentionOrder = {}
    if keepOverrides then
        for _, role in ipairs(roleOrder) do
            for _, slotIndex in ipairs(roleSlots[role]) do
                if assignments[slotIndex].locked == true then
                    retentionOrder[#retentionOrder + 1] = slotIndex
                end
            end
        end
    end
    for _, role in ipairs(roleOrder) do
        for _, slotIndex in ipairs(roleSlots[role]) do
            if not (keepOverrides and assignments[slotIndex].locked == true) then
                retentionOrder[#retentionOrder + 1] = slotIndex
            end
        end
    end

    local seen = {}
    for _, slotIndex in ipairs(retentionOrder) do
        local assignment = assignments[slotIndex]
        local name = assignment.name
        if name ~= "@Missing" then
            local expectedRole = slotRole[slotIndex]
            local member = groupSnapshot.byName[name]
            local actualRole = member and member.roleId
            local isStillInGroup = member ~= nil
            local keepManualPlacement = not shuffle and assignment.manual == true
            local keepExplicitLock = keepOverrides and assignment.locked == true
            local allowManualRoleOverride = (keepManualPlacement or keepExplicitLock)
                and isStillInGroup

            local deferRoleValidation = not shuffle and isStillInGroup and not actualRole
            if not isStillInGroup
                or (actualRole ~= expectedRole
                    and not allowManualRoleOverride and not deferRoleValidation)
                or seen[name] then
                assignment.name = "@Missing"
                assignment.manual = false
                assignment.locked = false
            else
                seen[name] = true
            end
        end
    end

    local reserved = {}
    for _, assignment in ipairs(assignments) do
        local keepManualPlacement = not shuffle and assignment.manual == true
        local keepExplicitLock = keepOverrides and assignment.locked == true

        if assignment.name ~= "@Missing"
            and (not shuffle or keepManualPlacement or keepExplicitLock) then
            reserved[assignment.name] = true
        end
        if not keepOverrides then assignment.locked = false end
        if shuffle and not keepExplicitLock then assignment.manual = false end
    end

    if avoidPrevious then
        local openSlots, previousNames, candidates = {}, {}, {}
        for slotIndex, assignment in ipairs(assignments) do
            local isPinned = assignment.name ~= "@Missing"
                and ((not shuffle)
                    or (keepOverrides and assignment.locked == true))
            if not isPinned then
                openSlots[#openSlots + 1] = slotIndex
                previousNames[slotIndex] = assignment.name
            end
        end
        for _, member in ipairs(groupSnapshot.players) do
            if member.roleId and not reserved[member.name] then
                candidates[#candidates + 1] = member
            end
        end
        local matched = TP.BuildShuffleAssignmentMap(openSlots, candidates, previousNames,
            function(slotIndex, candidate)
                return candidate.roleId == (slotRole[slotIndex] or LFG_ROLE_DPS)
            end)
        for _, slotIndex in ipairs(openSlots) do
            local assignment = assignments[slotIndex]
            local candidate = matched[slotIndex]
            assignment.name = candidate and candidate.name or "@Missing"
            assignment.manual = false
            assignment.locked = false
        end
    else
        for _, role in ipairs(roleOrder) do
            local available = {}
            for _, member in ipairs(members[role]) do
                if not reserved[member.name] then
                    table.insert(available, member.name)
                end
            end

            if shuffle then TP.ShuffleTable(available) end

            local nextIndex = 1
            for _, slotIndex in ipairs(roleSlots[role]) do
                local assignment = assignments[slotIndex]
                local isPinned = assignment.name ~= "@Missing"
                    and ((not shuffle)
                        or (keepOverrides and assignment.locked == true))
                if not isPinned then
                    assignment.name = available[nextIndex] or "@Missing"
                    assignment.manual = false
                    assignment.locked = false
                    nextIndex = nextIndex + 1
                end
            end
        end
    end

    TP.savedAssignments[zoneId][mechKey] = assignments
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    return assignments
end

function TP.AssignRoleAssignedMechanic(zoneId, mechKey, silent, deferUI)
    if not zoneId or not mechKey or not TP.GetMechanicAssignment(zoneId, mechKey) then
        return nil
    end
    local assignments = assignRoleBasedMechanic(zoneId, mechKey, false, true)
    if not assignments then return nil end
    if not silent then TP.lastMechanicShown = mechKey end
    if not deferUI and TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end
    return assignments
end

function TP.ShuffleRoleAssignedMechanic(zoneId, mechKey, keepOverrides, silent, avoidPrevious)
    if not zoneId or not mechKey or not TP.GetMechanicAssignment(zoneId, mechKey) then
        return nil
    end
    local assignments = assignRoleBasedMechanic(zoneId, mechKey, true, keepOverrides == true, avoidPrevious == true)
    if not assignments then return nil end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end
    return assignments
end

function TP.IsKnotMechanic(mechKey)
    return isKnotMechanic(mechKey)
end

function TP.GetKnotAssignments(mechKey)
    return ensureKnotAssignments(mechKey or TP.MECHANIC_KEYS.KNOT_HM) or {}
end

function TP.AssignKnotAssignments(mechKey, silent, deferUI)
    if type(mechKey) == "boolean" then silent = mechKey; mechKey = TP.MECHANIC_KEYS.KNOT_HM end
    mechKey = mechKey or TP.MECHANIC_KEYS.KNOT_HM
    if not isKnotMechanic(mechKey) then return nil end
    return TP.AssignRoleAssignedMechanic(KNOT_ZONE_ID, mechKey, silent, deferUI)
end

function TP.ShuffleKnotAssignments(mechKey, keepOverrides, silent, avoidPrevious)
    if type(mechKey) ~= "string" then
        silent = keepOverrides
        keepOverrides = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    if not isKnotMechanic(mechKey) then return nil end
    return TP.ShuffleRoleAssignedMechanic(KNOT_ZONE_ID, mechKey, keepOverrides, silent, avoidPrevious)
end

function TP.OverrideKnotAssignment(mechKey, positionIndex, playerName, silent)
    if type(mechKey) ~= "string" then
        playerName = positionIndex
        positionIndex = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local definition, roleSlots = getRoleAssignmentData(KNOT_ZONE_ID, mechKey)
    if not definition or not roleSlots or type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #(TP.GetMechanicPositions(KNOT_ZONE_ID, mechKey) or {}) or not playerName then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.NotifyWarning("TP-GROUP-001")
        return false
    end
    local assignments = ensureKnotAssignments(mechKey)
    if not assignments then return false end
    local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
        assignments, positionIndex, normalizedName)
    if displacedPlayerWillBeUnassigned == nil then return false end

    saveKnotAssignments(mechKey, assignments)
    if displacedPlayerWillBeUnassigned then
        TP.NotifyWarning(nil, "The replaced player is now unassigned because no empty position was available. Add a position or assign them manually.")
    end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if silent then
        TP.RefreshAssignmentDraft(KNOT_ZONE_ID, mechKey, assignments)
    else
        TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey)
    end
    return true
end

function TP.SetKnotPositionLocked(mechKey, positionIndex, locked)
    if type(mechKey) ~= "string" then
        locked = positionIndex
        positionIndex = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local positions = TP.GetMechanicPositions(KNOT_ZONE_ID, mechKey)
    if type(locked) ~= "boolean" or not positions or type(positionIndex) ~= "number" then
        return false
    end
    if positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or positionIndex > #positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(KNOT_ZONE_ID, mechKey, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local assignments = ensureKnotAssignments(mechKey)
    local assignment = assignments and assignments[positionIndex]
    if not assignment or not TP.SetAssignmentLockState(assignment, locked) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    saveKnotAssignments(mechKey, assignments)
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    return true
end

function TP.ClearKnotAssignments(mechKey)
    mechKey = mechKey or TP.MECHANIC_KEYS.KNOT_HM
    TP.savedAssignments = TP.savedAssignments or {}
    TP.savedAssignments[KNOT_ZONE_ID] = TP.savedAssignments[KNOT_ZONE_ID] or {}
    TP.savedAssignments[KNOT_ZONE_ID][mechKey] = nil
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    TP.lastMechanicShown = nil
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.NotifySuccess(mechKey .. " assignments cleared. Select the mechanic again to assign players.")
end

local function ensureHoFAssignments()
    local positions = TP.GetMechanicPositions(HOF_ZONE_ID, HOF_MECH_KEY)
    return positions and ensureAssignments(HOF_ZONE_ID, HOF_MECH_KEY, positions) or nil
end

local function saveHoFAssignments(assignments)
    TP.savedAssignments = TP.savedAssignments or {}
    TP.savedAssignments[HOF_ZONE_ID] = TP.savedAssignments[HOF_ZONE_ID] or {}
    TP.savedAssignments[HOF_ZONE_ID][HOF_MECH_KEY] = assignments
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
end

function TP.IsHoFMechanic(mechKey)
    return TP.GetMechanicAssignmentStrategy(HOF_ZONE_ID, mechKey)
        == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
end

function TP.GetHoFRoleForPosition(positionIndex)
    return TP.GetRequiredRoleForPosition(HOF_ZONE_ID, HOF_MECH_KEY, positionIndex)
end

function TP.AssignHoFAssignments(silent, deferUI)
    return TP.AssignRoleAssignedMechanic(HOF_ZONE_ID, HOF_MECH_KEY, silent, deferUI)
end

function TP.ShuffleHoFAssignments(keepOverrides, silent, avoidPrevious)
    return TP.ShuffleRoleAssignedMechanic(HOF_ZONE_ID, HOF_MECH_KEY, keepOverrides, silent, avoidPrevious)
end

function TP.OverrideHoFAssignment(positionIndex, playerName, silent)
    local _, _, _, slotRole = getRoleAssignmentData(HOF_ZONE_ID, HOF_MECH_KEY)
    local expectedRole = slotRole and slotRole[positionIndex]
    if not expectedRole or type(positionIndex) ~= "number"
        or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.NotifyWarning("TP-GROUP-001")
        return false
    end
    local assignments = ensureHoFAssignments()
    if not assignments then return false end
    local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
        assignments, positionIndex, normalizedName)
    if displacedPlayerWillBeUnassigned == nil then return false end

    saveHoFAssignments(assignments)
    if displacedPlayerWillBeUnassigned then
        TP.NotifyWarning(nil, "The replaced player is now unassigned because no empty position was available. Add a position or assign them manually.")
    end
    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if silent then
        TP.RefreshAssignmentDraft(HOF_ZONE_ID, HOF_MECH_KEY, assignments)
    else
        TP.PrintCurrentAssignments(HOF_ZONE_ID, HOF_MECH_KEY)
    end
    return true
end

function TP.SetHoFPositionLocked(positionIndex, locked)
    local positions = TP.GetMechanicPositions(HOF_ZONE_ID, HOF_MECH_KEY)
    if type(locked) ~= "boolean" or not positions or type(positionIndex) ~= "number" then
        return false
    end
    if positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or positionIndex > #positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(HOF_ZONE_ID, HOF_MECH_KEY, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local assignments = ensureHoFAssignments()
    local assignment = assignments and assignments[positionIndex]
    if not assignment or not TP.SetAssignmentLockState(assignment, locked) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    saveHoFAssignments(assignments)
    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    return true
end

function TP.ClearHoFAssignments()
    TP.savedAssignments = TP.savedAssignments or {}
    TP.savedAssignments[HOF_ZONE_ID] = TP.savedAssignments[HOF_ZONE_ID] or {}
    TP.savedAssignments[HOF_ZONE_ID][HOF_MECH_KEY] = nil
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    TP.lastMechanicShown = nil
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    TP.NotifySuccess("HoF Execute assignments cleared. Select Execute again to assign players.")
end

function TP.AssignToPositions(zoneId, mechKey, mechPositions, skip_message)


    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    if GetGroupSize() == 0 then

        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        if not skip_message then return TP.FormatPositions(mechObjects) end
        return nil
    end

    local groupSnapshot = TP.GetGroupSnapshot()
    local assignedNames = {}
    local duplicateFound = false

    for _, assignment in ipairs(mechObjects) do
        local name = assignment.name
        if name and name ~= "@Missing" then
            local keepManualPlacement = assignment.manual == true or assignment.locked == true
            local groupMember = groupSnapshot.byName[name]
            local isStillInGroup = groupMember ~= nil
            local isValidDPS = groupMember and groupMember.roleId == LFG_ROLE_DPS
            local deferRoleValidation = not keepManualPlacement and isStillInGroup
                and groupMember.roleId == nil
            if (keepManualPlacement and not isStillInGroup)
                or (not keepManualPlacement
                    and (not isStillInGroup or (not isValidDPS and not deferRoleValidation)))
                or assignedNames[name] then
                if assignedNames[name] then duplicateFound = true end
                assignment.name = "@Missing"
                assignment.manual = false
                assignment.locked = false
            else
                assignedNames[name] = true
            end
        end
    end

    local candidates = groupSnapshot.byRoleOnlineFirst[LFG_ROLE_DPS]
    local cursor = 1
    for _, assignment in ipairs(mechObjects) do
        if (assignment.name == "@Missing" or assignment.name == nil) and not assignment.locked then
            while candidates[cursor] and assignedNames[candidates[cursor].name] do
                cursor = cursor + 1
            end
            if not candidates[cursor] then break end
            local name = candidates[cursor].name
            assignment.name, assignment.manual = name, false
            assignedNames[name] = true
            cursor = cursor + 1
        end
    end

    if duplicateFound then
        TP.NotifySuccess("TrialPositions found and fixed duplicate saved assignments automatically.")
    end

    TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    if not skip_message then return TP.FormatPositions(mechObjects) end
end

function TP.ShuffleAllAssignments(zoneId, mechKey, mechPositions, keepOverrides, silent, avoidPrevious)


    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    if GetGroupSize() == 0 then
        for _, assignment in ipairs(mechObjects) do
            assignment.name = "@Missing"
            TP.NormalizeAssignmentRow(assignment)
        end
        TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
        TP.savedAssignments[zoneId][mechKey] = mechObjects
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return TP.FormatPositions(mechObjects)
    end

    local dps_members = TP.GetGroupSnapshot().byRole[LFG_ROLE_DPS]
    local lockedSlots = {}
    local reservedNames = {}
    local duplicateLockFound = false

    if keepOverrides then
        for slotIndex, assignment in ipairs(mechObjects) do
            local name = assignment.name
            if assignment.locked and name and name ~= "@Missing" then
                if TP.GetUnitTagByName(name) and not reservedNames[name] then
                    lockedSlots[slotIndex] = true
                    reservedNames[name] = true
                else
                    if reservedNames[name] then duplicateLockFound = true end
                    assignment.name = "@Missing"
                    assignment.manual = false
                    assignment.locked = false
                end
            end
        end
    end

    if avoidPrevious then
        local openSlots, previousNames, candidates = {}, {}, {}
        for slotIndex, position in ipairs(mechPositions) do
            local assignment = mechObjects[slotIndex]
            assignment.position = position
            if not lockedSlots[slotIndex] then
                openSlots[#openSlots + 1] = slotIndex
                previousNames[slotIndex] = assignment.name
            end
        end
        for _, member in ipairs(dps_members) do
            local name = member.name
            if not reservedNames[name] then
                candidates[#candidates + 1] = member
            end
        end
        local matched = TP.BuildShuffleAssignmentMap(openSlots, candidates, previousNames,
            function() return true end)
        for _, slotIndex in ipairs(openSlots) do
            local assignment = mechObjects[slotIndex]
            local candidate = matched[slotIndex]
            assignment.name = candidate and candidate.name or "@Missing"
            assignment.manual = false
            assignment.locked = false
        end
    else


        local shufflePool = {}
        for _, member in ipairs(dps_members) do
            local name = member.name
            if not reservedNames[name] then
                shufflePool[#shufflePool + 1] = name
            end
        end
        TP.ShuffleTable(shufflePool)

        local nextPlayer = 1
        for slotIndex, position in ipairs(mechPositions) do
            local assignment = mechObjects[slotIndex] or {}
            assignment.position = position
            if not lockedSlots[slotIndex] then
                assignment.name = shufflePool[nextPlayer] or "@Missing"
                assignment.manual = false
                assignment.locked = false
                nextPlayer = nextPlayer + 1
            end
            mechObjects[slotIndex] = assignment
        end
    end

    local seenNames = {}
    for _, assignment in ipairs(mechObjects) do
        local name = assignment.name
        if name and name ~= "@Missing" then
            if seenNames[name] then
                assignment.name = "@Missing"
                assignment.manual = false
                assignment.locked = false
                duplicateLockFound = true
            else
                seenNames[name] = true
            end
        end
    end

    if duplicateLockFound then
        TP.NotifySuccess("TrialPositions found and fixed duplicate saved assignments automatically.")
    end

    TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    local message = TP.FormatPositions(mechObjects)

    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end

    return message
end

function TP.SmartShuffleMechanic(zoneId, mechKey, keepOverrides)
    if not zoneId or not mechKey then return false end

    keepOverrides = keepOverrides ~= false

    local assignments
    if TP.GetMechanicAssignment(zoneId, mechKey) then
        assignments = TP.ShuffleRoleAssignedMechanic(zoneId, mechKey, keepOverrides, true, true)
    else
        local positions = TP.GetMechanicPositions(zoneId, mechKey)
        if not positions then return false end
        assignments = TP.ShuffleAllAssignments(
            zoneId, mechKey, positions, keepOverrides, true, true)
        TP.lastMechanicShown = mechKey
        if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    end
    return assignments ~= nil and assignments ~= false
end

function TP.PrintCurrentAssignments(zoneId, mechKey)
    if not zoneId or not mechKey or not TP.savedAssignments then return end
    local savedZone = TP.savedAssignments[zoneId]
    if not savedZone or not savedZone[mechKey] then return end

    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    local mechObjects = mechPositions and ensureAssignments(zoneId, mechKey, mechPositions) or savedZone[mechKey]
    TP.StartChatMessage(TP.FormatPositions(mechObjects), CHAT_CHANNEL_PARTY, nil, zoneId, mechKey)
end

function TP.OverrideAssignment(zoneId, mechKey, positionIndex, playerName, makePersistent, silent, lockDisplaced, moveValidated)
    local validIndex = type(positionIndex) == "number"
        and positionIndex >= 1
        and positionIndex == math.floor(positionIndex)

    if not zoneId or not mechKey or not validIndex or type(playerName) ~= "string" then
        TP.NotifyWarning(nil, "This assignment request is no longer valid. Refresh the assignment and try again.")
        return false
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechanicPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or type(mechanicPositions) ~= "table" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if positionIndex > #mechanicPositions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local selectedPlayer = TP.NormalizeName(playerName)
    if type(selectedPlayer) ~= "string" or selectedPlayer == "" then
        TP.NotifyWarning(nil, "Select a current group member and try again.")
        return false
    end
    local selectedUnitTag = TP.GetUnitTagByName(selectedPlayer)
    if not selectedUnitTag then
        TP.NotifyWarning("TP-GROUP-001")
        return false
    end

    local storedZone = type(TP.savedAssignments) == "table"
        and TP.savedAssignments[zoneId] or nil
    local storedRows = type(storedZone) == "table" and storedZone[mechKey] or nil

    local function readPlayerName(row)
        if type(row) ~= "table" or type(row.name) ~= "string"
            or row.name == "" or row.name == "@Missing" then
            return "@Missing"
        end
        return row.name
    end

    local existingSlotByPlayer = {}
    local replacementSlotIndex = nil
    for slotIndex = 1, #mechanicPositions do
        local occupant = readPlayerName(type(storedRows) == "table" and storedRows[slotIndex] or nil)
        if occupant ~= "@Missing" and not existingSlotByPlayer[occupant] then
            existingSlotByPlayer[occupant] = slotIndex
        elseif occupant == "@Missing" and slotIndex ~= positionIndex and not replacementSlotIndex then
            replacementSlotIndex = slotIndex
        end
    end

    local targetRow = type(storedRows) == "table" and storedRows[positionIndex] or nil
    if targetRow and targetRow.locked == true then
        TP.NotifyWarning("TP-ASSIGN-002")
        return false
    end
    local sourceIndex = existingSlotByPlayer[selectedPlayer]
    if sourceIndex and sourceIndex ~= positionIndex then
        local sourceRow = type(storedRows) == "table" and storedRows[sourceIndex] or nil
        if sourceRow and sourceRow.locked == true then
            TP.NotifyWarning("TP-ASSIGN-002")
            return false
        end
    end

    if lockDisplaced and not moveValidated then
        local snapshot = TP.GetGroupSnapshot()
        local selectedMember = snapshot.byName[selectedPlayer]
        if not selectedMember or selectedMember.roleId ~= TP.GetRequiredRoleForPosition(zoneId, mechKey, positionIndex) then
            TP.NotifyDragRoleProtection()
            return false
        end
        local displacedName = targetRow and targetRow.name or "@Missing"
        if displacedName ~= "@Missing" and sourceIndex and sourceIndex ~= positionIndex then
            local displacedMember = snapshot.byName[displacedName]
            if not displacedMember or displacedMember.roleId ~= TP.GetRequiredRoleForPosition(zoneId, mechKey, sourceIndex) then
                TP.NotifyDragRoleProtection()
                return false
            end
        end
    end

    local normalizedRows = ensureAssignments(zoneId, mechKey, mechanicPositions)
    local workingRows = {}
    local selectedPlayerCurrentSlot = existingSlotByPlayer[selectedPlayer]

    for slotIndex, sourceRow in ipairs(normalizedRows) do
        local rowCopy = {}
        for field, value in pairs(sourceRow) do
            rowCopy[field] = value
        end
        rowCopy.position = mechanicPositions[slotIndex]
        rowCopy.name = readPlayerName(rowCopy)
        rowCopy.locked = rowCopy.locked == true
        workingRows[slotIndex] = rowCopy
    end

    local displacedPlayer = workingRows[positionIndex].name
    local displacedPlayerWillBeUnassigned = false
    if displacedPlayer ~= "@Missing" and displacedPlayer ~= selectedPlayer then
        local moveToIndex = selectedPlayerCurrentSlot or replacementSlotIndex
        if moveToIndex and moveToIndex ~= positionIndex then
            workingRows[moveToIndex].name = displacedPlayer


            local lockManualMove = makePersistent == true or lockDisplaced == true
            local sourceHasPlayer = displacedPlayer ~= "@Missing"
            workingRows[moveToIndex].manual = sourceHasPlayer and lockManualMove or false
            workingRows[moveToIndex].locked = sourceHasPlayer and lockManualMove or false
            if not sourceHasPlayer then
                workingRows[moveToIndex].assignedRole = nil
            end
        else

            displacedPlayerWillBeUnassigned = true
        end
    end

    workingRows[positionIndex].name = selectedPlayer
    workingRows[positionIndex].manual = makePersistent == true or lockDisplaced == true
    workingRows[positionIndex].locked = makePersistent == true or lockDisplaced == true

    local occupiedPlayers = {[selectedPlayer] = true}
    for slotIndex, row in ipairs(workingRows) do
        if slotIndex ~= positionIndex then
            local occupant = row.name
            if occupant ~= "@Missing" then
                if occupiedPlayers[occupant] then
                    row.name = "@Missing"
                    row.manual = false
                    row.locked = false
                else
                    occupiedPlayers[occupant] = true
                end
            end
        end
    end


    TP.savedAssignments[zoneId][mechKey] = workingRows
    if TP.SV then
        TP.SV.savedAssignments = TP.savedAssignments
    end

    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if displacedPlayerWillBeUnassigned then
        TP.NotifyWarning(nil, displacedPlayer .. " is now unassigned because no empty position was available. Add a position or assign them manually.")
    end
    if silent then
        TP.RefreshAssignmentDraft(zoneId, mechKey, workingRows)
    else
        TP.PrintCurrentAssignments(zoneId, mechKey)
    end
    return true
end

function TP.MoveBuiltInAssignment(zoneId, mechKey, sourceIndex, targetIndex, playerName)
    if type(sourceIndex) ~= "number" or type(targetIndex) ~= "number"
        or sourceIndex < 1 or targetIndex < 1
        or sourceIndex ~= math.floor(sourceIndex) or targetIndex ~= math.floor(targetIndex)
        or sourceIndex == targetIndex then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions or sourceIndex > #positions or targetIndex > #positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local assignments = ensureAssignments(zoneId, mechKey, positions)
    local source = assignments and assignments[sourceIndex]
    local target = assignments and assignments[targetIndex]
    if not source or not target or source.name ~= playerName
        or not playerName or playerName == "@Missing" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local snapshot = TP.GetGroupSnapshot()
    local sourceMember = snapshot.byName[playerName]
    local targetRole = TP.GetRequiredRoleForPosition(zoneId, mechKey, targetIndex)
    if not sourceMember then
        TP.NotifyWarning("TP-GROUP-002")
        return false
    elseif sourceMember.roleId ~= targetRole then
        TP.NotifyDragRoleProtection()
        return false
    end
    if target.name and target.name ~= "@Missing" then
        local targetMember = snapshot.byName[target.name]
        local sourceRole = TP.GetRequiredRoleForPosition(zoneId, mechKey, sourceIndex)
        if not targetMember then
            TP.NotifyWarning("TP-GROUP-002")
            return false
        elseif targetMember.roleId ~= sourceRole then
            TP.NotifyDragRoleProtection()
            return false
        end
    end

    -- Only explicit, role-checked drops may move locked players.
    source.name, target.name = target.name, source.name
    source.assignedRole, target.assignedRole = target.assignedRole, source.assignedRole
    source.manual = source.name ~= "@Missing"
    source.locked = source.manual
    target.manual, target.locked = true, true
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.RefreshAssignmentDraft(zoneId, mechKey, assignments)
    return true
end

function TP.SetAssignmentLockState(assignment, locked)
    if type(assignment) ~= "table" or type(assignment.name) ~= "string"
        or assignment.name == "" or assignment.name == "@Missing"
        or type(locked) ~= "boolean" then
        return false
    end
    local shouldLock = locked
    assignment.locked = shouldLock
    assignment.manual = shouldLock
    assignment.override = nil
    return true
end

function TP.ClearAssignmentRow(assignment)
    if type(assignment) ~= "table" or type(assignment.name) ~= "string"
        or assignment.name == "" or assignment.name == "@Missing" then
        return false
    end
    if assignment.locked == true then
        TP.NotifyWarning("TP-ASSIGN-002")
        return false
    end

    assignment.name = "@Missing"
    assignment.assignedRole = nil
    assignment.manual = false
    assignment.locked = false
    assignment.override = nil
    return true
end

function TP.ClearAllPlayerAssignments()
    TP.InvalidateGroupSnapshot()
    TP.savedAssignments = {}

    if TP.SV then
        TP.SV.savedAssignments = TP.savedAssignments
        TP.SV.customAssignments = {}

        local assignmentTrash = TP.SV.customAssignmentTrash
        if type(assignmentTrash) == "table" then
            for _, entry in ipairs(assignmentTrash) do
                if type(entry) == "table" then
                    entry.assignments = {}
                end
            end
        end
    end

    TP.lastMechanicShown = nil
    TP.lastCustomMechanicShown = nil
    return true
end

function TP.SetAssignmentLocked(zoneId, mechKey, positionIndex, locked)
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if type(locked) ~= "boolean" or not positions or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechKey)
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        return TP.SetKnotPositionLocked(mechKey, positionIndex, locked) == true
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        return TP.SetHoFPositionLocked(positionIndex, locked) == true
    end

    if not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local assignments = ensureAssignments(zoneId, mechKey, positions)
    if not TP.SetAssignmentLockState(assignments[positionIndex], locked) then return false end
    TP.savedAssignments[zoneId][mechKey] = assignments
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    return true
end

function TP.ClearBuiltInAssignment(zoneId, mechKey, positionIndex)
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechKey)
    local assignments
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        assignments = ensureKnotAssignments(mechKey)
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        assignments = ensureHoFAssignments()
    else
        assignments = ensureAssignments(zoneId, mechKey, positions)
    end
    local assignment = assignments and assignments[positionIndex]
    if not TP.ClearAssignmentRow(assignment) then return false end
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        saveKnotAssignments(mechKey, assignments)
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        saveHoFAssignments(assignments)
    else
        TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
        TP.savedAssignments[zoneId][mechKey] = assignments
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.RefreshAssignmentDraft(zoneId, mechKey, assignments)
    return true
end

function TP.ClearOverride(zoneId, mechKey, positionIndex)
    if type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex) then
        return false
    end
    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or not mechPositions or positionIndex > #mechPositions then
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        return false
    end
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    local slot = mechObjects[positionIndex]
    if not slot or not TP.SetAssignmentLockState(slot, false) then
        return false
    end
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    return true
end

function TP.AssignSpecificMechanic(zoneId, mechName, silent)

    TP.InvalidateGroupSnapshot()

    if TP.UI then
        TP.UI.customLastMechanicId = nil
        TP.UI.assignmentsManuallyCollapsed = false
    end
    TP.lastMechanicShown = mechName

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechName)
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        TP.AssignKnotAssignments(mechName, silent)
        return
    end
    if strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        TP.AssignHoFAssignments(silent)
        return
    end
    if TP.GetMechanicAssignment(zoneId, mechName) then
        local assignments = TP.AssignRoleAssignedMechanic(zoneId, mechName, silent)
        if not assignments then TP.NotifyError("TP-ASSIGN-004") end
        return
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechName)
    if not trialData or not mechPositions then
        TP.NotifyWarning(nil, "This mechanic is no longer available. Refresh the list and try again.")
        return
    end


    local msg = TP.AssignToPositions(zoneId, mechName, mechPositions, silent)


    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end

    if msg and not silent then
        TP.StartChatMessage(msg, CHAT_CHANNEL_PARTY, nil, zoneId, mechName)
    end
end

function TP.ForceAssignPlayerToPosition(zoneId, mechKey, positionIndex, playerName)
    if not zoneId or not mechKey or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.NotifyWarning(nil, "This assignment request is no longer valid. Refresh the assignment and try again.")
        return
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or not mechPositions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return
    end
    if positionIndex > #mechPositions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return
    end

    local normalizedName = TP.NormalizeName(playerName)
    if not normalizedName or normalizedName == "" then
        TP.NotifyWarning(nil, "Select a current group member and try again.")
        return
    end
    if not TP.GetUnitTagByName(normalizedName) then
        TP.NotifyWarning("TP-GROUP-001")
        return
    end

    TP.savedAssignments = TP.savedAssignments or {}
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    local target = mechObjects[positionIndex]
    if target.locked then
        TP.NotifyWarning("TP-ASSIGN-002")
        return false
    end


    for index, assignment in ipairs(mechObjects) do
        if index ~= positionIndex and assignment.name == normalizedName and assignment.locked then
            TP.NotifyWarning("TP-ASSIGN-002")
            return false
        end
    end

    for index, assignment in ipairs(mechObjects) do
        if index ~= positionIndex and assignment.name == normalizedName then
            assignment.name = "@Missing"
            assignment.manual = false
            assignment.locked = false
        end
    end
    target.name = normalizedName

    target.manual = true
    target.locked = true
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    TP.NotifySuccess(string.format("%s was assigned to position %s in %s.",
        normalizedName, tostring(mechPositions[positionIndex]), tostring(mechKey)))
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.RefreshAssignmentDraft(zoneId, mechKey, mechObjects)
    return true
end
