-- TrialPositions_Custom_Model.lua
-- Custom assignment persistence, migration, IDs and assignment algorithms.

TrialPositions = TrialPositions or {}
local TP = TrialPositions

local ROLE_ORDER = { "tank", "healer", "dps", "any" }
local ROLE_LABELS = { tank = "Tank", healer = "Healer", dps = "DD", any = "Any" }
local NON_TRIALS_KEY = "non-trials"
local NON_TRIALS_LABEL = "Non-Trials"
TP.NON_TRIALS_KEY = NON_TRIALS_KEY
TP.NON_TRIALS_LABEL = NON_TRIALS_LABEL

local function normalizeRequiredRole(role)
    if role == "tank" or role == "healer" or role == "dps" or role == "any" then
        return role
    end

    return "any"
end
local MISSING = "@Missing"
local function copyTable(source)
    local result = {}
    if type(source) == "table" then
        for key, value in pairs(source) do
            if type(value) == "table" then
                result[key] = copyTable(value)
            else
                result[key] = value
            end
        end
    end
    return result
end

local normalizedSavedVariables
local normalizedCustomMechanics
local normalizedCustomAssignments
local normalizedCustomAssignmentTrash

local function numericKeys(source)
    local keys = {}
    for key in pairs(source) do
        if type(key) == "number" and key >= 1 and key == math.floor(key) then
            keys[#keys + 1] = key
        end
    end
    table.sort(keys)
    return keys
end

local function ensureTables()
    local savedVariables = TP.SV
    if type(savedVariables) ~= "table" then return false end
    if type(savedVariables.customTrials) ~= "table" then savedVariables.customTrials = {} end
    if type(savedVariables.customMechanics) ~= "table" then savedVariables.customMechanics = {} end
    if type(savedVariables.customAssignments) ~= "table" then savedVariables.customAssignments = {} end
    if type(savedVariables.customAssignmentTrash) ~= "table" then savedVariables.customAssignmentTrash = {} end
    savedVariables.nextCustomMechanicId = TP.SafeIdCounter(savedVariables.nextCustomMechanicId)

    -- Skip normalization while the saved table references remain unchanged.
    if normalizedSavedVariables == savedVariables
        and normalizedCustomMechanics == savedVariables.customMechanics
        and normalizedCustomAssignments == savedVariables.customAssignments
        and normalizedCustomAssignmentTrash == savedVariables.customAssignmentTrash then
        return true
    end

    while #TP.SV.customAssignmentTrash > 20 do
        table.remove(TP.SV.customAssignmentTrash)
    end

    for trialKey, mechanics in pairs(TP.SV.customMechanics) do
        if type(mechanics) ~= "table" then
            TP.SV.customMechanics[trialKey] = {}
        else
            local compact = {}
            for _, index in ipairs(numericKeys(mechanics)) do
                if type(mechanics[index]) == "table" then
                    compact[#compact + 1] = mechanics[index]
                end
            end
            TP.SV.customMechanics[trialKey] = compact
        end
    end

    for trialKey, mechanics in pairs(savedVariables.customAssignments) do
        if type(mechanics) ~= "table" then
            savedVariables.customAssignments[trialKey] = {}
        else
            for mechanicId, rows in pairs(mechanics) do
                if type(rows) ~= "table" then
                    mechanics[mechanicId] = nil
                else
                    for index, row in pairs(rows) do
                        if type(index) == "number" and index >= 1 and index == math.floor(index)
                            and type(row) == "table" then
                            TP.NormalizeAssignmentRow(row)
                        else
                            rows[index] = nil
                        end
                    end
                end
            end
        end
    end

    -- Reserve existing IDs before repairing missing or duplicate IDs.
    local reservedMechanicIds = {}
    for _, mechanics in pairs(TP.SV.customMechanics) do
        for _, mechanic in ipairs(mechanics) do
            local id = mechanic.id
            if type(id) == "string" and id ~= "" then reservedMechanicIds[id] = true end
        end
    end

    local usedMechanicIds = {}
    for trialKey, mechanics in pairs(TP.SV.customMechanics) do
        local group = savedVariables.customAssignments[trialKey]
        for _, mechanic in ipairs(mechanics) do
            mechanic.boss = nil

            local title = type(mechanic.title) == "string" and TP.TrimText(mechanic.title, 64) or ""
            mechanic.title = title ~= "" and title or "Recovered Assignment"

            local mechanicId = type(mechanic.id) == "string" and mechanic.id or nil
            if not mechanicId or mechanicId == "" or usedMechanicIds[mechanicId] then
                repeat
                    mechanicId = "mechanic_" .. tostring(TP.SV.nextCustomMechanicId)
                    TP.SV.nextCustomMechanicId = TP.SV.nextCustomMechanicId + 1
                until not usedMechanicIds[mechanicId] and not reservedMechanicIds[mechanicId]
                mechanic.id = mechanicId
            end
            usedMechanicIds[mechanicId] = true

            -- Compact positions and assignment rows together to preserve slot alignment.
            local sourcePositions = type(mechanic.positions) == "table" and mechanic.positions or {}
            local normalizedPositions = {}
            local rows = group and group[mechanicId]
            local aligned = rows and {}
            for _, positionIndex in ipairs(numericKeys(sourcePositions)) do

                if aligned then
                    aligned[#aligned + 1] = rows[positionIndex] or TP.NormalizeAssignmentRow({})
                end
                local position = sourcePositions[positionIndex]
                if type(position) == "table" then
                    local positionName = type(position.name) == "string"
                        and TP.TrimText(position.name, 48) or ""
                    position.name = positionName ~= "" and positionName or ("Position " .. tostring(#normalizedPositions + 1))
                    position.role = normalizeRequiredRole(position.role)
                    normalizedPositions[#normalizedPositions + 1] = position
                else
                    local positionName = type(position) == "string" and TP.TrimText(position, 48) or ""
                    normalizedPositions[#normalizedPositions + 1] = {
                        name = positionName ~= "" and positionName or ("Position " .. tostring(#normalizedPositions + 1)),
                        role = "any",
                    }
                end
            end
            if aligned and #aligned > 0 then group[mechanicId] = aligned end
            mechanic.positions = normalizedPositions
        end
    end

    normalizedSavedVariables = savedVariables
    normalizedCustomMechanics = savedVariables.customMechanics
    normalizedCustomAssignments = savedVariables.customAssignments
    normalizedCustomAssignmentTrash = savedVariables.customAssignmentTrash
    return true
end

local function index_mechanic_ids()
    local used = {}
    for _, mechanics in pairs(TP.SV.customMechanics) do
        for _, mechanic in ipairs(mechanics) do
            if mechanic.id then used[mechanic.id] = true end
        end
    end
    return used
end

-- Reuse the caller's ID index for batch operations.
local function allocate_mechanic_id(used)
    used = used or index_mechanic_ids()
    local number = TP.SafeIdCounter(TP.SV.nextCustomMechanicId)
    local candidate
    repeat
        candidate = "mechanic_" .. tostring(number)
        number = number + 1
    until not used[candidate]
    TP.SV.nextCustomMechanicId = number
    used[candidate] = true
    return candidate
end

TP.Custom = TP.Custom or {}
TP.Custom._NormalizeRequiredRole = normalizeRequiredRole
TP.Custom._EnsureTables = ensureTables
TP.Custom._CreateMechanicId = allocate_mechanic_id
TP.Custom._IndexMechanicIds = index_mechanic_ids

local function splitTrialKey(trialKey)
    if trialKey == NON_TRIALS_KEY then return "nonTrials" end
    if type(trialKey) ~= "string" then return nil end
    local kind, value = trialKey:match("^(%w+):(.+)$")
    if kind == "zone" then
        local zoneId = tonumber(value)
        if zoneId then return "zone", zoneId end
    end
    return nil
end

function TP.GetCustomTrialKeyForZone(zoneId)
    zoneId = tonumber(zoneId)
    return zoneId and ("zone:" .. tostring(zoneId)) or nil
end

function TP.GetCustomTrialName(trialKey)
    local kind, value = splitTrialKey(trialKey)
    if kind == "nonTrials" then return NON_TRIALS_LABEL end
    if kind == "zone" then
        return TP.GetTrialDisplayName(value)
    end
    return nil
end

function TP.GetCustomTrialZoneId(trialKey)
    local kind, value = splitTrialKey(trialKey)
    if kind == "zone" then return value end
    return nil
end

function TP.GetCustomMechanics(trialKey)
    if not ensureTables() then return {} end
    local mechanics = TP.SV.customMechanics[trialKey]
    if type(mechanics) ~= "table" then
        mechanics = {}
        TP.SV.customMechanics[trialKey] = mechanics
    end
    return mechanics
end

local function findMechanic(trialKey, mechanicId)

    local savedVariables = TP.SV
    local customMechanics = type(savedVariables) == "table" and savedVariables.customMechanics or nil
    local mechanics = type(customMechanics) == "table" and customMechanics[trialKey] or nil
    if type(mechanics) ~= "table" then return nil end
    for _, mechanic in ipairs(mechanics) do
        if mechanic and mechanic.id == mechanicId then return mechanic end
    end
    return nil
end

local function hasStoredCustomAssignment(trialKey, mechanicId, positionIndex)
    local savedVariables = TP.SV
    local customAssignments = type(savedVariables) == "table" and savedVariables.customAssignments or nil
    local byTrial = type(customAssignments) == "table" and customAssignments[trialKey] or nil
    local rows = type(byTrial) == "table" and byTrial[mechanicId] or nil
    local assignment = type(rows) == "table" and rows[positionIndex] or nil
    return type(assignment) == "table" and type(assignment.name) == "string"
        and assignment.name ~= "" and assignment.name ~= MISSING
end

local function ensureAssignmentTable(trialKey, mechanic)
    TP.SV.customAssignments[trialKey] = TP.SV.customAssignments[trialKey] or {}
    local saved = TP.SV.customAssignments[trialKey][mechanic.id]
    if type(saved) ~= "table" then saved = {} end

    for index, position in ipairs(mechanic.positions or {}) do
        local row = TP.NormalizeAssignmentRow(saved[index] or {})
        row.position = position.name
        position.role = normalizeRequiredRole(position.role)
        row.role = position.role
        saved[index] = row
    end
    for index = #saved, #(mechanic.positions or {}) + 1, -1 do saved[index] = nil end

    TP.SV.customAssignments[trialKey][mechanic.id] = saved
    return saved
end

local function roleMatches(requiredRole, playerRole)
    local normalizedRole = normalizeRequiredRole(requiredRole)
    return normalizedRole == "any" or normalizedRole == playerRole
end

local function rolePriority(role)

    local normalizedRole = normalizeRequiredRole(role)
    if normalizedRole == "any" then return 3 end
    if normalizedRole == "dps" then return 2 end
    return 1
end

local function saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.SV.customAssignments[trialKey] = TP.SV.customAssignments[trialKey] or {}
    TP.SV.customAssignments[trialKey][mechanicId] = assignments
end

function TP.DeleteCustomAssignmentToTrash(trialKey, mechanicId)
    if not ensureTables() then return false, "SAVED_DATA_NOT_READY" end
    if type(trialKey) ~= "string" or type(mechanicId) ~= "string" then
        return false, "INVALID_CUSTOM_ASSIGNMENT"
    end

    local mechanics = TP.GetCustomMechanics(trialKey)
    local foundIndex, mechanic
    for index, item in ipairs(mechanics) do
        if item and item.id == mechanicId then
            foundIndex, mechanic = index, item
            break
        end
    end
    if not foundIndex or not mechanic then
        return false, "CUSTOM_ASSIGNMENT_NOT_FOUND"
    end

    local savedAssignments = TP.SV.customAssignments[trialKey]
        and TP.SV.customAssignments[trialKey][mechanicId] or nil
    local entry = {
        trialKey = trialKey,
        originalIndex = foundIndex,
        mechanic = copyTable(mechanic),
        assignments = copyTable(savedAssignments or {}),
        deletedAt = GetTimeStamp(),
    }

    table.insert(TP.SV.customAssignmentTrash, 1, entry)
    while #TP.SV.customAssignmentTrash > 20 do
        table.remove(TP.SV.customAssignmentTrash)
    end

    table.remove(mechanics, foundIndex)
    if TP.SV.customAssignments[trialKey] then
        TP.SV.customAssignments[trialKey][mechanicId] = nil
    end
    return true
end

local function customMechanicIdExists(mechanicId)
    for _, mechanics in pairs(TP.SV.customMechanics or {}) do
        for _, mechanic in ipairs(mechanics or {}) do
            if mechanic and mechanic.id == mechanicId then return true end
        end
    end
    return false
end

local function makeRestoredTitleUnique(trialKey, title)
    local baseTitle = title or "Restored Assignment"
    local candidate = baseTitle
    local suffix = 2
    local function titleExists(value)
        for _, mechanic in ipairs(TP.GetCustomMechanics(trialKey)) do
            if mechanic and string.lower(tostring(mechanic.title or "")) == string.lower(value) then
                return true
            end
        end
        return false
    end
    while titleExists(candidate) do
        local suffixText = " (Restored " .. tostring(suffix) .. ")"
        local maxBase = math.max(1, 44 - #suffixText)
        local base = TP.TrimText(baseTitle, maxBase)
        candidate = base .. suffixText
        suffix = suffix + 1
    end
    return candidate
end

local function restoreCustomAssignmentFromTrash(index, deferNormalization)
    if not ensureTables() then return false, "SAVED_DATA_NOT_READY" end
    index = tonumber(index)
    if not index or index < 1 or index > #TP.SV.customAssignmentTrash or index % 1 ~= 0 then
        return false, "TRASH_ENTRY_NOT_FOUND"
    end

    local entry = TP.SV.customAssignmentTrash[index]
    if type(entry) ~= "table" or type(entry.trialKey) ~= "string"
        or type(entry.mechanic) ~= "table" then
        return false, "TRASH_ENTRY_DAMAGED"
    end
    if not TP.GetCustomTrialName(entry.trialKey) then
        return false, "TRASH_SOURCE_UNAVAILABLE"
    end

    local mechanic = copyTable(entry.mechanic)
    if type(mechanic.positions) ~= "table" or #mechanic.positions == 0 then
        return false, "TRASH_INVALID_POSITIONS"
    end

    if type(mechanic.id) ~= "string" or mechanic.id == "" or customMechanicIdExists(mechanic.id) then
        mechanic.id = allocate_mechanic_id()
    end
    mechanic.title = makeRestoredTitleUnique(entry.trialKey, tostring(mechanic.title or "Restored Assignment"))

    local mechanics = TP.GetCustomMechanics(entry.trialKey)
    local restoreIndex = tonumber(entry.originalIndex) or (#mechanics + 1)
    restoreIndex = math.max(1, math.min(#mechanics + 1, math.floor(restoreIndex)))
    table.insert(mechanics, restoreIndex, mechanic)
    TP.SV.customAssignments[entry.trialKey] = TP.SV.customAssignments[entry.trialKey] or {}
    if type(entry.assignments) == "table" then
        TP.SV.customAssignments[entry.trialKey][mechanic.id] = copyTable(entry.assignments)
    end

    table.remove(TP.SV.customAssignmentTrash, index)

    if not deferNormalization then
        normalizedSavedVariables = nil
        ensureTables()
    end
    return true, mechanic.title
end

function TP.RestoreCustomAssignmentFromTrash(index)
    return restoreCustomAssignmentFromTrash(index, false)
end

function TP.DeleteCustomAssignmentTrashEntry(index)
    if not ensureTables() then return false, "SAVED_DATA_NOT_READY" end
    index = tonumber(index)
    if not index or index < 1 or index > #TP.SV.customAssignmentTrash or index % 1 ~= 0 then
        return false, "TRASH_ENTRY_NOT_FOUND"
    end
    table.remove(TP.SV.customAssignmentTrash, index)
    return true
end

function TP.ClearCustomAssignmentTrash()
    if not ensureTables() then return false end
    TP.SV.customAssignmentTrash = {}
    return true
end

function TP.RestoreAllCustomAssignmentsFromTrash()
    if not ensureTables() then return 0, 0 end
    local restored, kept = 0, 0

    local index = 1
    while index <= #TP.SV.customAssignmentTrash do
        local ok = restoreCustomAssignmentFromTrash(index, true)
        if ok then
            restored = restored + 1
        else
            kept = kept + 1
            index = index + 1
        end
    end
    if restored > 0 then

        normalizedSavedVariables = nil
        ensureTables()
    end
    return restored, kept
end

function TP.AssignCustomMechanic(trialKey, mechanicId, silent, shuffle, avoidPrevious, unlockOverrides, skip_message)
    if not ensureTables() then return nil end
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return nil end

    local assignments = ensureAssignmentTable(trialKey, mechanic)

    if GetGroupSize() == 0 then
        if shuffle then
            for _, assignment in ipairs(assignments) do
                assignment.name = MISSING
                TP.NormalizeAssignmentRow(assignment)
            end
        elseif unlockOverrides then
            for _, assignment in ipairs(assignments) do
                assignment.locked = false
                assignment.manual = false
            end
        end
        saveCustomAssignments(trialKey, mechanicId, assignments)
        TP.lastCustomMechanicShown = mechanicId
        if not skip_message then return TP.FormatPositions(assignments) end
        return nil
    end

    local snapshot = TP.GetGroupSnapshot()
    local byName = snapshot.byName
    local players = shuffle and snapshot.players or snapshot.onlineFirstPlayers

    local order, used = {}, {}
    for priority = 1, 3 do
        for i, position in ipairs(mechanic.positions) do
            if rolePriority(position.role) == priority then order[#order + 1] = i end
        end
    end
    local previousNames = avoidPrevious and {} or nil
    if avoidPrevious or unlockOverrides then
        for index, row in ipairs(assignments) do
            if previousNames then previousNames[index] = row.name end
            if unlockOverrides then row.locked = false end
        end
    end

    local retentionOrder = {}
    for _, slotIndex in ipairs(order) do
        if not unlockOverrides and assignments[slotIndex].locked == true then
            retentionOrder[#retentionOrder + 1] = slotIndex
        end
    end
    for _, slotIndex in ipairs(order) do
        if unlockOverrides or assignments[slotIndex].locked ~= true then
            retentionOrder[#retentionOrder + 1] = slotIndex
        end
    end

    for _, slotIndex in ipairs(retentionOrder) do
        local definition = mechanic.positions[slotIndex]
        local assignment = assignments[slotIndex]
        local current = assignment.name
        local player = current and current ~= MISSING and byName[current] or nil
        local isLocked = assignment.locked == true and not unlockOverrides
        local keepManualPlacement = not shuffle and assignment.manual == true

        local deferRoleValidation = not shuffle and player and player.role == nil
        local valid = player and (roleMatches(definition.role, player.role)
            or isLocked or keepManualPlacement or deferRoleValidation) and not used[current]

        if shuffle and not isLocked then valid = false end
        if valid then
            used[player.name] = true
            assignment.assignedRole = player.role
        else
            assignment.name = MISSING
            assignment.assignedRole = nil
            assignment.manual = false
            assignment.locked = false
        end

        assignment.position = definition.name
        assignment.role = definition.role
    end

    local roleSpecificOpenSlots, anyOpenSlots = {}, {}
    for _, slotIndex in ipairs(order) do
        local assignment = assignments[slotIndex]
        local keepManualPlacement = not shuffle and assignment.manual == true
        if assignment.name == MISSING and not assignment.locked and not keepManualPlacement then
            if normalizeRequiredRole(mechanic.positions[slotIndex].role) == "any" then
                anyOpenSlots[#anyOpenSlots + 1] = slotIndex
            else
                roleSpecificOpenSlots[#roleSpecificOpenSlots + 1] = slotIndex
            end
        end
    end

    local function fillOpenSlots(slotIndexes)
        if #slotIndexes == 0 then return end

        if avoidPrevious then
            local candidates = {}
            for _, player in ipairs(players) do
                if player.role and not used[player.name] then
                    candidates[#candidates + 1] = player
                end
            end
            local matched = TP.BuildShuffleAssignmentMap(slotIndexes, candidates, previousNames,
                function(slotIndex, candidate)
                    return roleMatches(mechanic.positions[slotIndex].role, candidate.role)
                end)

            for _, slotIndex in ipairs(slotIndexes) do
                local assignment = assignments[slotIndex]
                local candidate = matched[slotIndex]
                assignment.name = candidate and candidate.name or MISSING
                assignment.assignedRole = candidate and candidate.role or nil
                assignment.manual = false
                assignment.locked = false
                if candidate then used[candidate.name] = true end
            end
            return
        end

        for _, slotIndex in ipairs(slotIndexes) do
            local assignment = assignments[slotIndex]
            local candidate
            if shuffle then
                local eligible = {}
                for _, player in ipairs(players) do
                    if player.role and not used[player.name]
                        and roleMatches(mechanic.positions[slotIndex].role, player.role) then
                        eligible[#eligible + 1] = player
                    end
                end
                TP.ShuffleTable(eligible)
                candidate = eligible[1]
            else
                for _, player in ipairs(players) do
                    if player.role and not used[player.name]
                        and roleMatches(mechanic.positions[slotIndex].role, player.role) then
                        candidate = player
                        break
                    end
                end
            end

            assignment.name = candidate and candidate.name or MISSING
            assignment.assignedRole = candidate and candidate.role or nil
            assignment.manual = false
            assignment.locked = false
            if candidate then used[candidate.name] = true end
        end
    end

    fillOpenSlots(roleSpecificOpenSlots)
    fillOpenSlots(anyOpenSlots)

    saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.lastCustomMechanicShown = mechanicId

    local message
    if not skip_message then message = TP.FormatPositions(assignments) end
    if not silent and TP.UI then TP.UI:PopulateMechanicList() end
    return message
end

function TP.OverrideCustomAssignment(trialKey, mechanicId, positionIndex, playerName, silent, lockDisplaced)
    local mechanic = findMechanic(trialKey, mechanicId)
    local definition = mechanic and mechanic.positions[positionIndex]
    if not definition then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    local normalizedName = TP.NormalizeName(playerName)
    if type(normalizedName) ~= "string" or normalizedName == "" then
        TP.NotifyWarning(nil, "Select a current group member and try again.")
        return false
    end

    local snapshot = TP.GetGroupSnapshot()
    local candidate = snapshot.byName[normalizedName]
    if not candidate then
        TP.NotifyWarning("TP-GROUP-001")
        return false
    end

    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local working = copyTable(assignments)
    local targetAssignment = working[positionIndex]
    if not targetAssignment then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end

    if lockDisplaced then

        if not roleMatches(definition.role, candidate.role) then
            TP.NotifyDragRoleProtection()
            return false
        end

        local sourceIndex
        for index, assignment in ipairs(working) do
            if assignment.name == normalizedName then
                sourceIndex = index
                break
            end
        end
        if not sourceIndex or sourceIndex == positionIndex then
            TP.NotifyWarning("TP-ASSIGN-001")
            return false
        end

        local sourceAssignment = working[sourceIndex]
        local displacedName = targetAssignment.name or MISSING
        if displacedName ~= MISSING then
            local displacedPlayer = snapshot.byName[displacedName]
            if not displacedPlayer then
                TP.NotifyWarning("TP-GROUP-002")
                return false
            end
            if not roleMatches(mechanic.positions[sourceIndex].role, displacedPlayer.role) then
                TP.NotifyDragRoleProtection()
                return false
            end
            sourceAssignment.name = displacedName
            sourceAssignment.assignedRole = displacedPlayer.role
            sourceAssignment.manual = true
            sourceAssignment.locked = true
        else
            sourceAssignment.name = MISSING
            sourceAssignment.assignedRole = nil
            sourceAssignment.manual = false
            sourceAssignment.locked = false
        end

        sourceAssignment.position = mechanic.positions[sourceIndex].name
        sourceAssignment.role = mechanic.positions[sourceIndex].role
        targetAssignment.name = normalizedName
        targetAssignment.position = definition.name
        targetAssignment.role = definition.role
        targetAssignment.assignedRole = candidate.role
        targetAssignment.manual = true
        targetAssignment.locked = true
    else

        local displacedName = targetAssignment.name or MISSING
        local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
            working, positionIndex, normalizedName)
        if displacedPlayerWillBeUnassigned == nil then return false end

        for _, assignment in ipairs(working) do
            local member = assignment.name ~= MISSING and snapshot.byName[assignment.name] or nil
            if member then assignment.assignedRole = member.role end
        end
        if displacedPlayerWillBeUnassigned then
            TP.NotifyWarning(nil, displacedName .. " is now unassigned because no empty position was available. Add a position or assign them manually.")
        end
    end

    local seen = {[normalizedName] = true}
    for index, assignment in ipairs(working) do
        if index ~= positionIndex and assignment.name ~= MISSING then
            if seen[assignment.name] then
                assignment.name = MISSING
                assignment.assignedRole = nil
                assignment.manual = false
                assignment.locked = false
            else
                seen[assignment.name] = true
            end
        end
    end

    saveCustomAssignments(trialKey, mechanicId, working)
    if TP.UI then TP.UI:PopulateMechanicList() end
    if silent then
        TP.RefreshAssignmentDraft(trialKey, mechanicId, working)
    else
        TP.PrintCustomAssignments(trialKey, mechanicId)
    end
    return true
end

function TP.ClearCustomAssignment(trialKey, mechanicId, positionIndex)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic or type(mechanic.positions) ~= "table" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex) or positionIndex > #mechanic.positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not hasStoredCustomAssignment(trialKey, mechanicId, positionIndex) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local slot = assignments[positionIndex]
    if not TP.ClearAssignmentRow(slot) then return false end
    saveCustomAssignments(trialKey, mechanicId, assignments)
    if TP.UI then TP.UI:PopulateMechanicList() end
    TP.RefreshAssignmentDraft(trialKey, mechanicId, assignments)
    return true
end

function TP.SetCustomAssignmentLock(trialKey, mechanicId, positionIndex, locked)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic or type(mechanic.positions) ~= "table" then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if type(locked) ~= "boolean" or type(positionIndex) ~= "number" or positionIndex < 1
        or positionIndex ~= math.floor(positionIndex) or positionIndex > #mechanic.positions then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not hasStoredCustomAssignment(trialKey, mechanicId, positionIndex) then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local assignment = assignments[positionIndex]
    if not assignment or assignment.name == MISSING then
        TP.NotifyWarning("TP-ASSIGN-001")
        return false
    end
    if not TP.SetAssignmentLockState(assignment, locked) then return false end
    saveCustomAssignments(trialKey, mechanicId, assignments)
    if TP.UI then TP.UI:PopulateMechanicList() end
    return true
end

function TP.PrintCustomAssignments(trialKey, mechanicId)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    TP.StartChatMessage(TP.FormatPositions(assignments), CHAT_CHANNEL_PARTY, nil, trialKey, mechanicId)
end

local function remapSavedCustomAssignmentsForPositionOrder(trialKey, mechanic, newPositions)
    if not mechanic or not mechanic.id or not TP.SV or type(TP.SV.customAssignments) ~= "table" then return end
    local trialAssignments = TP.SV.customAssignments[trialKey]
    local oldAssignments = trialAssignments and trialAssignments[mechanic.id]
    if type(oldAssignments) ~= "table" then return end

    local buckets = {}
    for index, oldPosition in ipairs(mechanic.positions or {}) do
        local key = string.lower(TP.TrimText(oldPosition.name, 48))
        buckets[key] = buckets[key] or {}
        if oldAssignments[index] then table.insert(buckets[key], oldAssignments[index]) end
    end

    local reordered = {}
    local usedAssignments = {}
    for index, newPosition in ipairs(newPositions or {}) do
        local key = string.lower(TP.TrimText(newPosition.name, 48))
        local bucket = buckets[key]
        local assignment = bucket and table.remove(bucket, 1) or nil
        if assignment then usedAssignments[assignment] = true end

        if not assignment then
            local sameIndex = oldAssignments[index]
            if sameIndex and not usedAssignments[sameIndex] then
                assignment = sameIndex
                usedAssignments[assignment] = true
            end
        end
        if not assignment then assignment = { name = MISSING, locked = false } end
        assignment.position = newPosition.name
        assignment.role = newPosition.role
        if assignment.name == MISSING then assignment.assignedRole = nil end
        reordered[index] = assignment
    end
    trialAssignments[mechanic.id] = reordered
end

local function migrateLegacyCustomTrials()
    if TP.SV.legacyCustomTrialsMigrated then return end
    local remaining = {}
    for _, trial in ipairs(TP.SV.customTrials or {}) do
        local zoneId, trialId
        if type(trial) == "table" then
            zoneId = tonumber(trial.zoneId)
            trialId = trial.id
        end
        if zoneId and trialId and TP.GetTrialData(zoneId) then
            local oldKey = "custom:" .. tostring(trialId)
            local newKey = "zone:" .. tostring(zoneId)
            TP.SV.customMechanics[newKey] = TP.SV.customMechanics[newKey] or {}
            TP.SV.customAssignments[newKey] = TP.SV.customAssignments[newKey] or {}
            local target = TP.SV.customMechanics[newKey]
            for _, mechanic in ipairs(TP.SV.customMechanics[oldKey] or {}) do
                local baseTitle = TP.TrimText(mechanic.title or "Imported Assignment", 44)
                local title = baseTitle
                local suffix = 2
                local duplicate = true
                while duplicate do
                    duplicate = false
                    for _, existing in ipairs(target) do
                        if string.lower(existing.title or "") == string.lower(title) then
                            duplicate = true
                            title = TP.TrimText(baseTitle, 36) .. " (Imported " .. tostring(suffix) .. ")"
                            suffix = suffix + 1
                            break
                        end
                    end
                end
                mechanic.title = title
                table.insert(target, mechanic)
                local oldAssignments = TP.SV.customAssignments[oldKey]
                if oldAssignments and oldAssignments[mechanic.id] then
                    TP.SV.customAssignments[newKey][mechanic.id] = oldAssignments[mechanic.id]
                end
            end
            TP.SV.customMechanics[oldKey] = nil
            TP.SV.customAssignments[oldKey] = nil
        else

            table.insert(remaining, trial)
        end
    end
    TP.SV.customTrials = remaining
    TP.SV.legacyCustomTrialsMigrated = true
end

TP.Custom.Model = {
    ROLE_ORDER = ROLE_ORDER,
    ROLE_LABELS = ROLE_LABELS,
    normalizeRequiredRole = normalizeRequiredRole,
    copyTable = copyTable,
    ensureTables = ensureTables,
    allocate_mechanic_id = allocate_mechanic_id,
    splitTrialKey = splitTrialKey,
    findMechanic = findMechanic,
    ensureAssignmentTable = ensureAssignmentTable,
    remapSavedCustomAssignmentsForPositionOrder = remapSavedCustomAssignmentsForPositionOrder,
    migrateLegacyCustomTrials = migrateLegacyCustomTrials,
}
