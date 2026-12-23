-- TrialPositions_Core.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.SV = nil
TP.savedAssignments = nil

local function getCurrentDPS(onlineFirst)
    local dpsMap = {}
    local orderedNames = {}
    local snapshot = TP.GetGroupSnapshot()
    local members = onlineFirst and snapshot.onlineFirstPlayers or snapshot.players
    for _, member in ipairs(members) do
        -- A dead player is still a member of the trial group and still owns a
        -- DPS slot. Death must not reduce the roster used for assignments.
        if member.roleId == LFG_ROLE_DPS then
            dpsMap[member.name] = member.unitTag
            orderedNames[#orderedNames + 1] = member.name
        end
    end
    return dpsMap, orderedNames
end

local function ensureAssignments(zoneId, mechKey, mechPositions)
    if type(TP.savedAssignments) ~= "table" then TP.savedAssignments = {} end
    if type(TP.savedAssignments[zoneId]) ~= "table" then TP.savedAssignments[zoneId] = {} end

    local mechObjects = TP.savedAssignments[zoneId][mechKey]
    if type(mechObjects) ~= "table" then mechObjects = {} end

    -- SavedVariables may contain old or partially corrupted rows. Normalize
    -- every slot before assignment code indexes into it. Chat-section metadata
    -- is derived from the canonical mechanic definition, never trusted from SV.
    local mechanicDefinition = TP.GetMechanicDefinition(zoneId, mechKey)
    local function getChatMetadata(slotIndex, displayPosition)
        for _, section in ipairs((mechanicDefinition and mechanicDefinition.chatSections) or {}) do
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

    for i, pos in ipairs(mechPositions) do
        local section, chatPosition = getChatMetadata(i, pos)
        if type(mechObjects[i]) ~= "table" then
            mechObjects[i] = { name = "@Missing", position = pos, manual = false, locked = false }
        else
            mechObjects[i].position = pos
            if not mechObjects[i].name then mechObjects[i].name = "@Missing" end
            -- Legacy `override` represented a manually retained assignment and
            -- the old lock state. Preserve both meanings when migrating it.
            local legacyOverride = mechObjects[i].override == true
            if mechObjects[i].manual == nil then
                mechObjects[i].manual = legacyOverride
            elseif type(mechObjects[i].manual) ~= "boolean" then
                mechObjects[i].manual = false
            end
            if mechObjects[i].locked == nil then
                mechObjects[i].locked = legacyOverride
            elseif type(mechObjects[i].locked) ~= "boolean" then
                mechObjects[i].locked = false
            end
            -- RC.1 could persist a manual placement without its lock because
            -- one compatibility path wrote manual=true/locked=false. Under the
            -- unified manual-action contract, promote that saved state once so
            -- existing player placements receive the lock after upgrading.
            if mechObjects[i].manual == true and mechObjects[i].locked == false then
                mechObjects[i].locked = true
            end
            if mechObjects[i].name == "@Missing" then
                mechObjects[i].manual = false
                mechObjects[i].locked = false
            end
            mechObjects[i].override = nil
        end
        mechObjects[i].section = section
        mechObjects[i].chatPosition = section and chatPosition or nil
    end

    -- Remove slots left behind if a mechanic definition was shortened.
    for i = #mechObjects, #mechPositions + 1, -1 do
        mechObjects[i] = nil
    end

    TP.savedAssignments[zoneId][mechKey] = mechObjects
    return mechObjects
end

-- Read the persisted row without normalizing or creating SavedVariables tables.
-- Mutation paths use this guard before calling ensureAssignments.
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

-- Role assignment configuration is defined next to each mechanic in Data.lua.
-- This module only translates semantic role names into ESO's numeric role IDs.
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
            TP.msg("Unknown role name in assignment data: " .. tostring(roleName))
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
            TP.msg("Invalid role order in assignment data for " .. tostring(mechKey))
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

    -- TrialPositions uses three assignment roles: Tank, Healer and DD.
    -- Explicit Tank/Healer slots are retained; every other built-in slot is DD.
    if configuredRole == LFG_ROLE_TANK or configuredRole == LFG_ROLE_HEAL then
        return configuredRole
    end
    return LFG_ROLE_DPS
end

-- Reusable randomized matching for smart shuffle. First maximize assignments
-- without putting anyone back into their previous unlocked slot; only genuinely
-- unmatched slots may fall back to their previous eligible player. Locked names
-- are excluded by the caller, so they cannot be duplicated elsewhere.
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

    -- First find the largest possible assignment without repeating anyone's
    -- previous position. Only an unmatched root slot may use its previous player
    -- as a fallback; a displaced slot can only move through non-repeat edges.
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

-- Built-in Knot, HoF and custom assignments share the same manual swap rules.
-- A manual move locks every occupied row whose player changes, so both sides of
-- a swap are protected immediately and the lock indicator matches the behavior.
function TP.ApplyManualAssignmentSwap(assignments, positionIndex, normalizedName)
    local target = assignments[positionIndex]
    if type(target) ~= "table" then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return nil
    end

    -- Collect every occurrence instead of stopping at the first one. Older or
    -- damaged SavedVariables may contain duplicate player rows; a later locked
    -- duplicate must not be bypassed by an earlier unlocked copy.
    local matchingIndices = {}
    local oldIndex
    for index, assignment in ipairs(assignments) do
        if assignment.name == normalizedName then
            matchingIndices[#matchingIndices + 1] = index
            if index == positionIndex then oldIndex = index end
        end
    end
    if not oldIndex then oldIndex = matchingIndices[1] end

    -- A player lock protects every occupied copy of that player's assignment.
    -- Explicit unlock is required before any duplicate can be moved or removed.
    if target.locked == true then
        TP.msg("TARGET_LOCKED: Unlock the destination player first.")
        return nil
    end
    for _, index in ipairs(matchingIndices) do
        if index ~= positionIndex and assignments[index].locked == true then
            TP.msg("LOCKED_ASSIGNMENT: Unlock this player before moving them.")
            return nil
        end
    end

    -- Repair unambiguous duplicate copies after the lock checks pass. This
    -- prevents one player from remaining assigned to multiple positions after
    -- a successful manual move in a previously inconsistent saved lineup.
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
        -- A user-confirmed placement is both manually retained and locked.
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
        -- A hard shuffle releases locks and manual pins even when no roster is
        -- available to reshuffle. Keep occupants visible as a reusable template.
        if keepOverrides ~= true then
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
    -- Initial/automatic fills prefer online players. A deliberate shuffle
    -- keeps its previous roster ordering and randomization behavior.
    local members = shuffle and groupSnapshot.byRole or groupSnapshot.byRoleOnlineFirst
    local memberByName = {}

    -- Track all actual group roles. A manual assignment is retained during
    -- automatic refreshes even across role mismatches; explicit locks additionally
    -- survive a shuffle when keepOverrides is enabled.
    for _, role in ipairs({LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS}) do
        for _, member in ipairs(members[role] or {}) do
            memberByName[member.name] = role
        end
    end

    -- Validate and retain occupants in the configured role order, not raw row
    -- order. Explicit locks get first claim when damaged SavedVariables contain
    -- duplicate names; otherwise an earlier unlocked duplicate could displace a
    -- later locked row. On an ordinary refresh, every still-valid automatic
    -- assignment is retained as well as manual/locked placements.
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
            local actualRole = memberByName[name]
            local isStillInGroup = groupSnapshot.byName[name] ~= nil
            local keepManualPlacement = not shuffle and assignment.manual == true
            local keepExplicitLock = keepOverrides and assignment.locked == true
            local allowManualRoleOverride = (keepManualPlacement or keepExplicitLock)
                and isStillInGroup
            -- A temporarily unresolved role is not evidence that an existing
            -- assignment became invalid. Keep it through ordinary refreshes;
            -- once ESO reports a role again, the next refresh validates it.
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
        -- Normal refreshes reserve all occupants that survived validation. A
        -- shuffle reserves only explicit locks; unlocked occupants are eligible
        -- for the deliberate redistribution requested by the user.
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

local function assignKnotRoles(mechKey, shuffle, keepOverrides, avoidPrevious)
    if not isKnotMechanic(mechKey) then return nil end
    return assignRoleBasedMechanic(KNOT_ZONE_ID, mechKey, shuffle, keepOverrides, avoidPrevious)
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
    local assignments = assignKnotRoles(mechKey, false, true)
    if not assignments then return nil end
    if not silent then TP.lastMechanicShown = mechKey end
    if not deferUI and TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey) end
    return assignments
end

function TP.ShuffleKnotAssignments(mechKey, keepOverrides, silent, avoidPrevious)
    if type(mechKey) ~= "string" then
        silent = keepOverrides
        keepOverrides = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local assignments = assignKnotRoles(mechKey, true, keepOverrides == true, avoidPrevious == true)
    if not assignments then return nil end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey) end
    return assignments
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
        TP.msg("ASSIGNMENT_CHANGED: Refresh the lineup and try again.")
        return false
    end
    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.msg("PLAYER_NOT_IN_GROUP: This player is no longer in your group.")
        return false
    end
    local assignments = ensureKnotAssignments(mechKey)
    if not assignments then return false end
    local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
        assignments, positionIndex, normalizedName)
    if displacedPlayerWillBeUnassigned == nil then return false end

    saveKnotAssignments(mechKey, assignments)
    if displacedPlayerWillBeUnassigned then
        TP.msg("The replaced player is now unassigned because no empty position was available.")
    end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey) end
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
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(KNOT_ZONE_ID, mechKey, positionIndex)) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
        return false
    end

    local assignments = ensureKnotAssignments(mechKey)
    local assignment = assignments and assignments[positionIndex]
    if not assignment or not TP.SetAssignmentLockState(assignment, locked) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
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
    TP.msg(mechKey .. " assignments cleared. Click the mechanic to assign again.")
end

-- =========================================================
-- vHoF LAST BOSS
-- Orange 1/2: Healers; Red 1/2: Tanks; N/W/E/S: two DPS each.
-- =========================================================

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

local function assignHoFRoles(shuffle, keepOverrides, avoidPrevious)
    return assignRoleBasedMechanic(HOF_ZONE_ID, HOF_MECH_KEY, shuffle, keepOverrides, avoidPrevious)
end

function TP.IsHoFMechanic(mechKey)
    return TP.GetMechanicAssignmentStrategy(HOF_ZONE_ID, mechKey)
        == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS
end

function TP.GetHoFRoleForPosition(positionIndex)
    return TP.GetRequiredRoleForPosition(HOF_ZONE_ID, HOF_MECH_KEY, positionIndex)
end

function TP.AssignHoFAssignments(silent, deferUI)
    local assignments = assignHoFRoles(false, true)
    if not assignments then return nil end

    if not silent then
        TP.lastMechanicShown = HOF_MECH_KEY
    end
    if not deferUI and TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if not silent then
        TP.PrintCurrentAssignments(HOF_ZONE_ID, HOF_MECH_KEY)
    end
    return assignments
end

function TP.ShuffleHoFAssignments(keepOverrides, silent, avoidPrevious)
    local assignments = assignHoFRoles(true, keepOverrides == true, avoidPrevious == true)
    if not assignments then return nil end

    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if not silent then
        TP.PrintCurrentAssignments(HOF_ZONE_ID, HOF_MECH_KEY)
    end
    return assignments
end

function TP.OverrideHoFAssignment(positionIndex, playerName, silent)
    local _, _, _, slotRole = getRoleAssignmentData(HOF_ZONE_ID, HOF_MECH_KEY)
    local expectedRole = slotRole and slotRole[positionIndex]
    if not expectedRole or type(positionIndex) ~= "number"
        or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.msg("ASSIGNMENT_CHANGED: Refresh the lineup and try again.")
        return false
    end

    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.msg("PLAYER_NOT_IN_GROUP: This player is no longer in your group.")
        return false
    end
    local assignments = ensureHoFAssignments()
    if not assignments then return false end
    local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
        assignments, positionIndex, normalizedName)
    if displacedPlayerWillBeUnassigned == nil then return false end

    saveHoFAssignments(assignments)
    if displacedPlayerWillBeUnassigned then
        TP.msg("The replaced player is now unassigned because no empty position was available.")
    end
    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if not silent then TP.PrintCurrentAssignments(HOF_ZONE_ID, HOF_MECH_KEY) end
    return true
end

function TP.SetHoFPositionLocked(positionIndex, locked)
    local positions = TP.GetMechanicPositions(HOF_ZONE_ID, HOF_MECH_KEY)
    if type(locked) ~= "boolean" or not positions or type(positionIndex) ~= "number" then
        return false
    end
    if positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or positionIndex > #positions then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(HOF_ZONE_ID, HOF_MECH_KEY, positionIndex)) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
        return false
    end

    local assignments = ensureHoFAssignments()
    local assignment = assignments and assignments[positionIndex]
    if not assignment or not TP.SetAssignmentLockState(assignment, locked) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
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
    TP.msg("HoF Last Boss assignments cleared. Click Last Boss to assign again.")
end

function TP.AssignToPositions(zoneId, mechKey, mechPositions)
    -- Prepare every configured position first. This keeps the panel expandable
    -- even when the group is empty or no DPS member can currently be assigned.
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    if GetGroupSize() == 0 then
        -- Match Knot and HoF: opening a mechanic always prepares its complete
        -- chat template, even when every position is still @Missing. Preserve
        -- existing saved assignments while no group data is available.
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return TP.FormatPositions(mechObjects)
    end

    local dpsMap, orderedDPSNames = getCurrentDPS(true)
    local groupSnapshot = TP.GetGroupSnapshot()
    local assignedNames = {}
    local duplicateFound = false

    -- Keep valid DPS assignments and manually placed or explicitly locked
    -- players from any role. Both remain while the player is in the group,
    -- even if the role API is temporarily unavailable.
    for _, assignment in ipairs(mechObjects) do
        local name = assignment.name
        if name and name ~= "@Missing" then
            local keepManualPlacement = assignment.manual == true or assignment.locked == true
            local groupMember = groupSnapshot.byName[name]
            local isStillInGroup = groupMember ~= nil
            local isValidDPS = dpsMap[name] ~= nil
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

    -- The snapshot is ordered by ESO group index, so newly assigned players
    -- are chosen deterministically rather than through unordered table pairs.
    local unassigned = {}
    for _, name in ipairs(orderedDPSNames) do
        if not assignedNames[name] then
            unassigned[#unassigned + 1] = name
        end
    end

    local nextUnassigned = 1
    for _, assignment in ipairs(mechObjects) do
        if (assignment.name == "@Missing" or assignment.name == nil)
            and not assignment.locked then
            local nextName = unassigned[nextUnassigned]
            if nextName then
                assignment.name = nextName
                assignment.manual = false
                assignedNames[nextName] = true
                nextUnassigned = nextUnassigned + 1
            end
        end
    end

    if duplicateFound then
        TP.msg("Duplicate saved assignments were repaired automatically.")
    end

    TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    return TP.FormatPositions(mechObjects)
end

function TP.ShuffleAllAssignments(zoneId, mechKey, mechPositions, keepOverrides, silent, avoidPrevious)
    -- Match the normal click path: create visible placeholder slots even before
    -- there are group members available to shuffle.
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    if GetGroupSize() == 0 then
        -- Hard shuffle clears locks even while the group is disbanded. Saved
        -- occupants remain as a template and can be reassigned on the next visit.
        if keepOverrides ~= true then
            for _, assignment in ipairs(mechObjects) do
                assignment.locked = false
                assignment.manual = false
            end
        end
        TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
        TP.savedAssignments[zoneId][mechKey] = mechObjects
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return TP.FormatPositions(mechObjects)
    end

    local _, orderedDPSNames = getCurrentDPS()
    local lockedSlots = {}
    local reservedNames = {}
    local duplicateLockFound = false

    -- Preserve explicit locks for any player who is still in the group. Manual
    -- placements are intentionally eligible for an unlocked shuffle.
    -- Keep only the first copy of a
    -- malformed duplicate lock so one player can never occupy two positions.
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
        for _, name in ipairs(orderedDPSNames) do
            if not reservedNames[name] then
                candidates[#candidates + 1] = {name = name, roleId = LFG_ROLE_DPS}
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
        -- Exclude locked players from the shuffle pool instead of generating
        -- duplicates and clearing them after the shuffle has already run.
        local shufflePool = {}
        for _, name in ipairs(orderedDPSNames) do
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

    -- Defensive final uniqueness check protects against unexpected or
    -- hand-edited SavedVariables without altering valid locked assignments.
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
        TP.msg("Duplicate saved shuffle assignments were repaired automatically.")
    end

    TP.savedAssignments[zoneId] = TP.savedAssignments[zoneId] or {}
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    local message = TP.FormatPositions(mechObjects)

    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end

    return message
end

-- Header action: keep all existing strategy-specific shufflers and lock rules;
-- only request the no-repeat matching mode and suppress the old chat side effect.
function TP.SmartShuffleMechanic(zoneId, mechKey, keepOverrides)
    if not zoneId or not mechKey then return false end
    -- Preserve the historical behavior unless the caller explicitly requests
    -- a reset shuffle. Both paths reuse each mechanic's existing role-aware
    -- shuffle implementation and the shared no-repeat matcher.
    keepOverrides = keepOverrides ~= false

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechKey)
    local assignments
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        assignments = TP.ShuffleKnotAssignments(mechKey, keepOverrides, true, true)
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        assignments = TP.ShuffleHoFAssignments(keepOverrides, true, true)
    elseif TP.GetMechanicAssignment(zoneId, mechKey) then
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
    TP.StartChatMessage(TP.FormatPositions(mechObjects), CHAT_CHANNEL_PARTY)
end

-- Applies a manual assignment to a temporary copy first. The saved table is
-- replaced only after the full move and uniqueness checks have succeeded.
function TP.OverrideAssignment(zoneId, mechKey, positionIndex, playerName, makePersistent, silent, lockDisplaced, moveValidated)
    local validIndex = type(positionIndex) == "number"
        and positionIndex >= 1
        and positionIndex == math.floor(positionIndex)

    if not zoneId or not mechKey or not validIndex or type(playerName) ~= "string" then
        TP.msg("INVALID_ASSIGNMENT: The assignment request is invalid.")
        return false
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechanicPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or type(mechanicPositions) ~= "table" then
        TP.msg("ASSIGNMENT_CHANGED: This mechanic is no longer available. Refresh and try again.")
        return false
    end
    if positionIndex > #mechanicPositions then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return false
    end

    local selectedPlayer = TP.NormalizeName(playerName)
    if type(selectedPlayer) ~= "string" or selectedPlayer == "" then
        TP.msg("INVALID_PLAYER: Select a valid group member.")
        return false
    end
    local selectedUnitTag = TP.GetUnitTagByName(selectedPlayer)
    if not selectedUnitTag then
        TP.msg("PLAYER_NOT_IN_GROUP: This player is no longer in your group.")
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

    -- Build a one-pass index of current occupants and identify a free slot.
    -- If the board is full and the selected player is not already assigned,
    -- the displaced occupant will become unassigned rather than blocking the
    -- requested manual replacement.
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

    -- Player locks protect both the destination occupant and the selected
    -- player's current row for every manual action, including context-menu
    -- Assign/Replace. Drag-and-drop adds role validation below.
    local targetRow = type(storedRows) == "table" and storedRows[positionIndex] or nil
    if targetRow and targetRow.locked == true then
        TP.msg("TARGET_LOCKED: Unlock the destination player first.")
        return false
    end
    local sourceIndex = existingSlotByPlayer[selectedPlayer]
    if sourceIndex and sourceIndex ~= positionIndex then
        local sourceRow = type(storedRows) == "table" and storedRows[sourceIndex] or nil
        if sourceRow and sourceRow.locked == true then
            TP.msg("LOCKED_ASSIGNMENT: Unlock this player before moving them.")
            return false
        end
    end

    -- Drag-and-drop adds role validation; lock validation is shared with
    -- ordinary manual Assign/Replace actions above.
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

    -- ensureAssignments is the canonical SavedVariables normalizer. Work on
    -- copies of its rows so a failed move never leaves a half-swapped lineup.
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
            -- A manual replacement or drag swap locks every player whose slot
            -- changed, including the displaced occupant moved into the source/free row.
            local lockManualMove = makePersistent == true or lockDisplaced == true
            local sourceHasPlayer = displacedPlayer ~= "@Missing"
            workingRows[moveToIndex].manual = sourceHasPlayer and lockManualMove or false
            workingRows[moveToIndex].locked = sourceHasPlayer and lockManualMove or false
            if not sourceHasPlayer then
                workingRows[moveToIndex].assignedRole = nil
            end
        else
            -- A manual cross-role replacement may bring in someone who does
            -- not occupy any slot in this mechanic. If the lineup is full,
            -- allow the requested assignment and release the displaced player.
            displacedPlayerWillBeUnassigned = true
        end
    end

    workingRows[positionIndex].name = selectedPlayer
    workingRows[positionIndex].manual = makePersistent == true or lockDisplaced == true
    workingRows[positionIndex].locked = makePersistent == true or lockDisplaced == true

    -- The clicked destination has priority. Every other name is retained only
    -- once, making the final lineup deterministic even with damaged old data.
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

    -- Commit as a single reference replacement after validation is complete.
    TP.savedAssignments[zoneId][mechKey] = workingRows
    if TP.SV then
        TP.SV.savedAssignments = TP.savedAssignments
    end

    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    if displacedPlayerWillBeUnassigned then
        TP.msg(displacedPlayer .. " is now unassigned because no empty position was available.")
    end
    if not silent then TP.PrintCurrentAssignments(zoneId, mechKey) end
    return true
end

-- One validated entry point for drag-and-drop across all built-in strategies.
-- It reuses the established override/swap functions so persisted locks and
-- special Knot/HoF behavior stay consistent with the traditional UI actions.
function TP.MoveBuiltInAssignment(zoneId, mechKey, sourceIndex, targetIndex, playerName)
    if type(sourceIndex) ~= "number" or type(targetIndex) ~= "number"
        or sourceIndex < 1 or targetIndex < 1
        or sourceIndex ~= math.floor(sourceIndex) or targetIndex ~= math.floor(targetIndex)
        or sourceIndex == targetIndex then
        TP.msg("ASSIGNMENT_CHANGED: Refresh the lineup and try again.")
        return false
    end
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions or sourceIndex > #positions or targetIndex > #positions then
        TP.msg("ASSIGNMENT_CHANGED: Refresh the lineup and try again.")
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
    local source = assignments and assignments[sourceIndex]
    local target = assignments and assignments[targetIndex]
    if not source or not target or source.name ~= playerName
        or not playerName or playerName == "@Missing" then
        TP.msg("ASSIGNMENT_CHANGED: Refresh the lineup and try again.")
        return false
    end
    if source.locked then
        TP.msg("LOCKED_ASSIGNMENT: Unlock this player before moving them.")
        return false
    end
    if target.locked then
        TP.msg("TARGET_LOCKED: Unlock the destination player first.")
        return false
    end

    local snapshot = TP.GetGroupSnapshot()
    local sourceMember = snapshot.byName[playerName]
    local targetRole = TP.GetRequiredRoleForPosition(zoneId, mechKey, targetIndex)
    if not sourceMember then
        TP.msg("PLAYER_NOT_IN_GROUP: The dragged player left the group. Move cancelled.")
        return false
    elseif sourceMember.roleId ~= targetRole then
        TP.NotifyDragRoleProtection()
        return false
    end
    if target.name and target.name ~= "@Missing" then
        local targetMember = snapshot.byName[target.name]
        local sourceRole = TP.GetRequiredRoleForPosition(zoneId, mechKey, sourceIndex)
        if not targetMember then
            TP.msg("PLAYER_NOT_IN_GROUP: The target player left the group. Move cancelled.")
            return false
        elseif targetMember.roleId ~= sourceRole then
            TP.NotifyDragRoleProtection()
            return false
        end
    end

    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        return TP.OverrideKnotAssignment(mechKey, targetIndex, playerName, true) == true
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        return TP.OverrideHoFAssignment(targetIndex, playerName, true) == true
    else
        return TP.OverrideAssignment(zoneId, mechKey, targetIndex, playerName,
            true, true, true, true)
    end
end

-- Shared lock semantics for built-in and custom assignment rows. A manual
-- placement is locked immediately; explicitly unlocking it also releases its
-- manual pin so a later automatic refresh may place it according to role again.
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

-- Shared row removal semantics for built-in and custom assignments. A locked
-- occupant must be explicitly unlocked before the slot can be cleared.
function TP.ClearAssignmentRow(assignment)
    if type(assignment) ~= "table" or type(assignment.name) ~= "string"
        or assignment.name == "" or assignment.name == "@Missing" then
        return false
    end
    if assignment.locked == true then
        TP.msg("LOCKED_ASSIGNMENT: Unlock this player before removing them.")
        return false
    end

    assignment.name = "@Missing"
    assignment.assignedRole = nil
    assignment.manual = false
    assignment.locked = false
    assignment.override = nil
    return true
end

function TP.SetAssignmentLocked(zoneId, mechKey, positionIndex, locked)
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if type(locked) ~= "boolean" or not positions or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #positions then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return false
    end

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechKey)
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        return TP.SetKnotPositionLocked(mechKey, positionIndex, locked) == true
    elseif strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        return TP.SetHoFPositionLocked(positionIndex, locked) == true
    end

    if not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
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

-- Remove one occupied built-in slot through the same normalized storage path
-- used by assignment, refresh and lock operations. Special mechanics retain
-- their strategy-specific save helpers but share identical row semantics.
function TP.ClearBuiltInAssignment(zoneId, mechKey, positionIndex)
    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #positions then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return false
    end
    if not hasAssignedPlayer(getStoredAssignmentRow(zoneId, mechKey, positionIndex)) then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer assigned. Refresh and try again.")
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
    -- Passive overview mode has no group listeners. Refresh the shared roster
    -- before this first calculation so a newly selected mechanic cannot use a
    -- snapshot cached before a group or role change.
    TP.InvalidateGroupSnapshot()

    -- Select and render the mechanic before touching the chat edit box. In ESO,
    -- StartChatInput can change UI focus/scene state; rendering afterwards made
    -- ordinary mechanics remain collapsed even though the button click fired.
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
        if not assignments then TP.msg("Could not assign role-based mechanic.") end
        return
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechName)
    if not trialData or not mechPositions then
        TP.msg("Invalid mechanic selection.")
        return
    end

    -- AssignToPositions prepares every @Missing slot when the group is empty.
    local msg = TP.AssignToPositions(zoneId, mechName, mechPositions)

    -- Draw the expanded slot list first; only then open the prefilled chat.
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end

    if msg and not silent then
        TP.StartChatMessage(msg, CHAT_CHANNEL_PARTY)
    end
end

function TP.ForceAssignPlayerToPosition(zoneId, mechKey, positionIndex, playerName)
    if not zoneId or not mechKey or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.msg("INVALID_ASSIGNMENT: The assignment request is invalid.")
        return
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or not mechPositions then
        TP.msg("ASSIGNMENT_CHANGED: This mechanic is no longer available. Refresh and try again.")
        return
    end
    if positionIndex > #mechPositions then
        TP.msg("ASSIGNMENT_CHANGED: This position is no longer available. Refresh and try again.")
        return
    end

    local normalizedName = TP.NormalizeName(playerName)
    if not normalizedName or normalizedName == "" then
        TP.msg("INVALID_PLAYER: Select a valid group member.")
        return
    end
    if not TP.GetUnitTagByName(normalizedName) then
        TP.msg("PLAYER_NOT_IN_GROUP: This player is no longer in your group.")
        return
    end

    TP.savedAssignments = TP.savedAssignments or {}
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    local target = mechObjects[positionIndex]
    if target.locked then
        TP.msg("TARGET_LOCKED: Unlock the destination player first.")
        return false
    end
    -- Validate every existing copy before mutating so a locked source can never
    -- be silently cleared by this force-assignment path.
    for index, assignment in ipairs(mechObjects) do
        if index ~= positionIndex and assignment.name == normalizedName and assignment.locked then
            TP.msg("LOCKED_ASSIGNMENT: Unlock this player before moving them.")
            return false
        end
    end
    -- Keep this public helper from leaving the same player in two slots.
    for index, assignment in ipairs(mechObjects) do
        if index ~= positionIndex and assignment.name == normalizedName then
            assignment.name = "@Missing"
            assignment.manual = false
            assignment.locked = false
        end
    end
    target.name = normalizedName
    -- This compatibility/public API is still a user-driven assignment path.
    -- Keep it consistent with the UI picker and drag handlers: a manual
    -- placement is visibly locked until the user explicitly unlocks it.
    target.manual = true
    target.locked = true
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    local message = TP.FormatPositions({{name = normalizedName, position = mechPositions[positionIndex]}})
    TP.msg(message .. " (" .. mechKey .. ")")
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    return true
end
