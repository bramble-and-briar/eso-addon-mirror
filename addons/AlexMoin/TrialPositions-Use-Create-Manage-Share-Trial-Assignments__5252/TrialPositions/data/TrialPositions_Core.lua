-- TrialPositions_Core.lua
TrialPositions = TrialPositions or {}
local TP = TrialPositions

TP.SV = nil
TP.savedAssignments = nil

local function getCurrentDPS()
    local dpsMap = {}
    local orderedNames = {}
    local snapshot = TP.GetGroupSnapshot()
    for _, member in ipairs(snapshot.players) do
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
    local mechanicDefinition = TP.GetMechanicDefinition and TP.GetMechanicDefinition(zoneId, mechKey)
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
            mechObjects[i] = { name = "@Missing", position = pos, override = false }
        else
            mechObjects[i].position = pos
            if not mechObjects[i].name then mechObjects[i].name = "@Missing" end
            if mechObjects[i].override == nil then mechObjects[i].override = false end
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

local function getRoleAssignmentData(zoneId, mechKey)
    local definition = TP.GetMechanicAssignment(zoneId, mechKey)
    if not definition then return nil end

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
        table.insert(roleOrder, roleId)
    end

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

local function assignRoleBasedMechanic(zoneId, mechKey, shuffle, keepOverrides)
    local _, roleSlots, roleOrder, slotRole = getRoleAssignmentData(zoneId, mechKey)
    if not roleSlots then return nil end

    local positions = TP.GetMechanicPositions(zoneId, mechKey)
    if not positions then return nil end

    local assignments = ensureAssignments(zoneId, mechKey, positions)
    if GetGroupSize() == 0 then
        TP.savedAssignments[zoneId][mechKey] = assignments
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return assignments
    end

    local groupSnapshot = TP.GetGroupSnapshot()
    local members = groupSnapshot.byRole
    local memberByName = {}

    -- Track all actual group roles so a deliberately manual cross-role override
    -- can survive refreshes; only roles listed in roleOrder receive auto-filled slots.
    for _, role in ipairs({LFG_ROLE_TANK, LFG_ROLE_HEAL, LFG_ROLE_DPS}) do
        for _, member in ipairs(members[role] or {}) do
            memberByName[member.name] = role
        end
    end

    -- Automatic assignments must match their slot role. A manual override is
    -- an explicit exception: keep it across refreshes as long as that player
    -- is still in the group and is not duplicated in another slot.
    local seen = {}
    for slotIndex, assignment in ipairs(assignments) do
        local name = assignment.name
        if name ~= "@Missing" then
            local expectedRole = slotRole[slotIndex]
            local actualRole = memberByName[name]
            local isStillInGroup = groupSnapshot.byName[name] ~= nil
            local allowManualRoleOverride = keepOverrides
                and assignment.override == true and isStillInGroup
            if not isStillInGroup
                or (actualRole ~= expectedRole and not allowManualRoleOverride)
                or (not actualRole and not allowManualRoleOverride)
                or seen[name] then
                assignment.name = "@Missing"
                assignment.override = false
            else
                seen[name] = true
            end
        end
    end

    local reserved = {}
    if keepOverrides then
        for _, assignment in ipairs(assignments) do
            if assignment.override and assignment.name ~= "@Missing" then
                reserved[assignment.name] = true
            end
        end
    else
        for _, assignment in ipairs(assignments) do
            assignment.override = false
        end
    end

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
            local isLocked = keepOverrides and assignment.override and assignment.name ~= "@Missing"
            if not isLocked then
                assignment.name = available[nextIndex] or "@Missing"
                assignment.override = false
                nextIndex = nextIndex + 1
            end
        end
    end

    TP.savedAssignments[zoneId][mechKey] = assignments
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    return assignments
end

local function assignKnotRoles(mechKey, shuffle, keepOverrides)
    if not isKnotMechanic(mechKey) then return nil end
    return assignRoleBasedMechanic(KNOT_ZONE_ID, mechKey, shuffle, keepOverrides)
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

function TP.ShuffleRoleAssignedMechanic(zoneId, mechKey, keepOverrides)
    if not zoneId or not mechKey or not TP.GetMechanicAssignment(zoneId, mechKey) then
        return nil
    end
    local assignments = assignRoleBasedMechanic(zoneId, mechKey, true, keepOverrides == true)
    if not assignments then return nil end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.PrintCurrentAssignments(zoneId, mechKey)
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

function TP.ShuffleKnotAssignments(mechKey, keepOverrides, silent)
    if type(mechKey) ~= "string" then
        silent = keepOverrides
        keepOverrides = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local assignments = assignKnotRoles(mechKey, true, keepOverrides == true)
    if not assignments then return nil end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    if not silent then TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey) end
    return assignments
end

function TP.OverrideKnotAssignment(mechKey, positionIndex, playerName)
    if type(mechKey) ~= "string" then
        playerName = positionIndex
        positionIndex = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local definition, roleSlots = getRoleAssignmentData(KNOT_ZONE_ID, mechKey)
    if not definition or not roleSlots or type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex)
        or positionIndex > #(TP.GetMechanicPositions(KNOT_ZONE_ID, mechKey) or {}) or not playerName then
        TP.msg("Invalid Knot assignment selection.")
        return
    end
    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.msg("That player is no longer in the group.")
        return
    end
    local assignments = ensureKnotAssignments(mechKey)
    if not assignments then return end
    local target = assignments[positionIndex]
    local displacedPlayerWillBeUnassigned = false
    local oldIndex
    for i, assignment in ipairs(assignments) do
        if assignment.name == normalizedName then oldIndex = i; break end
    end

    -- Manual swaps may cross Tank/Healer/DD slot roles. The real role badge is
    -- shown beside the player, and both swapped rows are retained as overrides.
    if oldIndex == positionIndex then
        target.override = true
    elseif oldIndex then
        local displacedName = target.name or "@Missing"
        assignments[oldIndex].name = displacedName
        assignments[oldIndex].override = displacedName ~= "@Missing"
        target.name = normalizedName
        target.override = true
    else
        local emptyIndex
        for i, assignment in ipairs(assignments) do
            if i ~= positionIndex and assignment.name == "@Missing" then
                emptyIndex = i
                break
            end
        end
        if emptyIndex and target.name ~= "@Missing" then
            assignments[emptyIndex].name = target.name
            assignments[emptyIndex].override = true
        elseif target.name ~= "@Missing" then
            displacedPlayerWillBeUnassigned = true
        end
        target.name = normalizedName
        target.override = true
    end
    saveKnotAssignments(mechKey, assignments)
    if displacedPlayerWillBeUnassigned then
        TP.msg("The replaced player is now unassigned because no empty position was available.")
    end
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
    TP.PrintCurrentAssignments(KNOT_ZONE_ID, mechKey)
end

function TP.SetKnotPositionLocked(mechKey, positionIndex, locked)
    if type(mechKey) ~= "string" then
        locked = positionIndex
        positionIndex = mechKey
        mechKey = TP.MECHANIC_KEYS.KNOT_HM
    end
    local assignments = ensureKnotAssignments(mechKey)
    local assignment = assignments and assignments[positionIndex]
    if not assignment then return end
    assignment.override = locked == true
    saveKnotAssignments(mechKey, assignments)
    TP.lastMechanicShown = mechKey
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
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

local function assignHoFRoles(shuffle, keepOverrides)
    return assignRoleBasedMechanic(HOF_ZONE_ID, HOF_MECH_KEY, shuffle, keepOverrides)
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

function TP.ShuffleHoFAssignments(keepOverrides, silent)
    local assignments = assignHoFRoles(true, keepOverrides == true)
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

function TP.OverrideHoFAssignment(positionIndex, playerName)
    local _, _, _, slotRole = getRoleAssignmentData(HOF_ZONE_ID, HOF_MECH_KEY)
    local expectedRole = slotRole and slotRole[positionIndex]
    if not expectedRole or type(positionIndex) ~= "number"
        or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.msg("Invalid HoF assignment selection.")
        return
    end

    local normalizedName = TP.NormalizeName(playerName)
    local unitTag = TP.GetUnitTagByName(normalizedName)
    if not normalizedName or not unitTag then
        TP.msg("That player is no longer in the group.")
        return
    end
    local assignments = ensureHoFAssignments()
    if not assignments then return end
    local target = assignments[positionIndex]
    local displacedPlayerWillBeUnassigned = false
    local oldIndex

    for i, assignment in ipairs(assignments) do
        if assignment.name == normalizedName then
            oldIndex = i
            break
        end
    end

    -- Manual swaps may cross Tank/Healer/DD slot roles. The actual group role
    -- remains visible on the player row and both sides are stored as overrides.
    if oldIndex == positionIndex then
        target.override = true
    elseif oldIndex then
        local displacedName = target.name or "@Missing"
        assignments[oldIndex].name = displacedName
        assignments[oldIndex].override = displacedName ~= "@Missing"
        target.name = normalizedName
        target.override = true
    else
        local emptyIndex
        for slotIndex, assignment in ipairs(assignments) do
            if slotIndex ~= positionIndex and assignment.name == "@Missing" then
                emptyIndex = slotIndex
                break
            end
        end
        if emptyIndex and target.name ~= "@Missing" then
            assignments[emptyIndex].name = target.name
            assignments[emptyIndex].override = true
        elseif target.name ~= "@Missing" then
            displacedPlayerWillBeUnassigned = true
        end
        target.name = normalizedName
        target.override = true
    end

    saveHoFAssignments(assignments)
    if displacedPlayerWillBeUnassigned then
        TP.msg("The replaced player is now unassigned because no empty position was available.")
    end
    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
    TP.PrintCurrentAssignments(HOF_ZONE_ID, HOF_MECH_KEY)
end

function TP.SetHoFPositionLocked(positionIndex, locked)
    local assignments = ensureHoFAssignments()
    local assignment = assignments and assignments[positionIndex]
    if not assignment then return end

    assignment.override = locked == true
    saveHoFAssignments(assignments)
    TP.lastMechanicShown = HOF_MECH_KEY
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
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

    local dpsMap, orderedDPSNames = getCurrentDPS()
    local groupSnapshot = TP.GetGroupSnapshot()
    local assignedNames = {}
    local duplicateFound = false

    -- Keep valid DPS assignments and explicit manual overrides from any role.
    -- An override is retained while the player remains in the group, including
    -- when the player is dead or the live role API is temporarily unavailable.
    for _, assignment in ipairs(mechObjects) do
        local name = assignment.name
        if name and name ~= "@Missing" then
            local isManualOverride = assignment.override == true
            local isStillInGroup = groupSnapshot.byName[name] ~= nil
            local isValidDPS = dpsMap[name] ~= nil
            if (isManualOverride and not isStillInGroup)
                or (not isManualOverride and not isValidDPS)
                or assignedNames[name] then
                if assignedNames[name] then duplicateFound = true end
                assignment.name = "@Missing"
                assignment.override = false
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
            and not assignment.override then
            local nextName = unassigned[nextUnassigned]
            if nextName then
                assignment.name = nextName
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
    TP.SV.savedAssignments = TP.savedAssignments

    return TP.FormatPositions(mechObjects)
end

function TP.ShuffleAllAssignments(zoneId, mechKey, mechPositions, keepOverrides)
    -- Match the normal click path: create visible placeholder slots even before
    -- there are group members available to shuffle.
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    if GetGroupSize() == 0 then
        if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
        return nil
    end

    local _, orderedDPSNames = getCurrentDPS()
    local lockedSlots = {}
    local reservedNames = {}
    local duplicateLockFound = false

    -- Preserve explicit locks for any player who is still in the group,
    -- including cross-role manual overrides. Keep only the first copy of a
    -- malformed duplicate lock so one player can never occupy two positions.
    if keepOverrides then
        for slotIndex, assignment in ipairs(mechObjects) do
            local name = assignment.name
            if assignment.override and name and name ~= "@Missing" then
                if TP.GetUnitTagByName(name) and not reservedNames[name] then
                    lockedSlots[slotIndex] = true
                    reservedNames[name] = true
                else
                    if reservedNames[name] then duplicateLockFound = true end
                    assignment.name = "@Missing"
                    assignment.override = false
                end
            end
        end
    end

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
            assignment.override = false
            nextPlayer = nextPlayer + 1
        end
        mechObjects[slotIndex] = assignment
    end

    -- Defensive final uniqueness check protects against unexpected or
    -- hand-edited SavedVariables without altering valid locked assignments.
    local seenNames = {}
    for _, assignment in ipairs(mechObjects) do
        local name = assignment.name
        if name and name ~= "@Missing" then
            if seenNames[name] then
                assignment.name = "@Missing"
                assignment.override = false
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
    TP.SV.savedAssignments = TP.savedAssignments

    local message = TP.FormatPositions(mechObjects)

    TP.PrintCurrentAssignments(zoneId, mechKey)

    return message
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
function TP.OverrideAssignment(zoneId, mechKey, positionIndex, playerName, makePersistent)
    local validIndex = type(positionIndex) == "number"
        and positionIndex >= 1
        and positionIndex == math.floor(positionIndex)

    if not zoneId or not mechKey or not validIndex or type(playerName) ~= "string" then
        TP.msg("Invalid override arguments.")
        return false
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechanicPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or type(mechanicPositions) ~= "table" then
        TP.msg("Mechanic not found for override.")
        return false
    end
    if positionIndex > #mechanicPositions then
        TP.msg("Invalid override position.")
        return false
    end

    local selectedPlayer = TP.NormalizeName(playerName)
    if type(selectedPlayer) ~= "string" or selectedPlayer == "" then
        TP.msg("Invalid player name for override.")
        return false
    end
    if not TP.GetUnitTagByName(selectedPlayer) then
        TP.msg("That player is no longer in the group.")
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
        rowCopy.override = rowCopy.override == true
        workingRows[slotIndex] = rowCopy
    end

    local displacedPlayer = workingRows[positionIndex].name
    local displacedPlayerWillBeUnassigned = false
    if displacedPlayer ~= "@Missing" and displacedPlayer ~= selectedPlayer then
        local moveToIndex = selectedPlayerCurrentSlot or replacementSlotIndex
        if moveToIndex and moveToIndex ~= positionIndex then
            workingRows[moveToIndex].name = displacedPlayer
            workingRows[moveToIndex].override = false
        else
            -- A manual cross-role replacement may bring in someone who does
            -- not occupy any slot in this mechanic. If the lineup is full,
            -- allow the requested assignment and release the displaced player.
            displacedPlayerWillBeUnassigned = true
        end
    end

    workingRows[positionIndex].name = selectedPlayer
    workingRows[positionIndex].override = makePersistent and true or false

    -- The clicked destination has priority. Every other name is retained only
    -- once, making the final lineup deterministic even with damaged old data.
    local occupiedPlayers = {[selectedPlayer] = true}
    for slotIndex, row in ipairs(workingRows) do
        if slotIndex ~= positionIndex then
            local occupant = row.name
            if occupant ~= "@Missing" then
                if occupiedPlayers[occupant] then
                    row.name = "@Missing"
                    row.override = false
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
    TP.PrintCurrentAssignments(zoneId, mechKey)
    return true
end

function TP.ClearOverride(zoneId, mechKey, positionIndex)
    if type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex) then return end
    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or not mechPositions or positionIndex > #mechPositions then return end
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    local slot = mechObjects[positionIndex]
    if not slot then return end
    slot.override = false
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end
    if TP.UI and TP.UI.PopulateMechanicList then
        TP.UI:PopulateMechanicList()
    end
end

function TP.AssignSpecificMechanic(zoneId, mechName)
    -- Select and render the mechanic before touching the chat edit box. In ESO,
    -- StartChatInput can change UI focus/scene state; rendering afterwards made
    -- ordinary mechanics remain collapsed even though the button click fired.
    TP.lastMechanicShown = mechName

    local strategy = TP.GetMechanicAssignmentStrategy(zoneId, mechName)
    if strategy == TP.ASSIGNMENT_STRATEGIES.KNOT then
        TP.AssignKnotAssignments(mechName, false)
        return
    end
    if strategy == TP.ASSIGNMENT_STRATEGIES.HOF_LAST_BOSS then
        TP.AssignHoFAssignments(false)
        return
    end
    if TP.GetMechanicAssignment(zoneId, mechName) then
        local assignments = TP.AssignRoleAssignedMechanic(zoneId, mechName, false)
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

    if msg then
        TP.StartChatMessage(msg, CHAT_CHANNEL_PARTY)
    end
end

function TP.ForceAssignPlayerToPosition(zoneId, mechKey, positionIndex, playerName)
    if not zoneId or not mechKey or type(positionIndex) ~= "number"
        or positionIndex < 1 or positionIndex ~= math.floor(positionIndex) or not playerName then
        TP.msg("Invalid force-assign arguments.")
        return
    end

    local trialData = TP.GetTrialData(zoneId)
    local mechPositions = TP.GetMechanicPositions(zoneId, mechKey)
    if not trialData or not mechPositions then
        TP.msg("Mechanic not found for manual assign.")
        return
    end
    if positionIndex > #mechPositions then
        TP.msg("Invalid force-assign position.")
        return
    end

    local normalizedName = TP.NormalizeName(playerName)
    if not normalizedName or normalizedName == "" then
        TP.msg("Invalid player name for manual assign.")
        return
    end
    if not TP.GetUnitTagByName(normalizedName) then
        TP.msg("That player is no longer in the group.")
        return
    end

    TP.savedAssignments = TP.savedAssignments or {}
    local mechObjects = ensureAssignments(zoneId, mechKey, mechPositions)
    -- Keep this public helper from leaving the same player in two slots.
    for index, assignment in ipairs(mechObjects) do
        if index ~= positionIndex and assignment.name == normalizedName then
            assignment.name = "@Missing"
            assignment.override = false
        end
    end

    local target = mechObjects[positionIndex]
    target.name = normalizedName
    target.override = true
    TP.savedAssignments[zoneId][mechKey] = mechObjects
    if TP.SV then TP.SV.savedAssignments = TP.savedAssignments end

    local message = TP.FormatPositions({{name = normalizedName, position = mechPositions[positionIndex]}})
    TP.msg(message .. " (" .. mechKey .. ")")
    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
end
