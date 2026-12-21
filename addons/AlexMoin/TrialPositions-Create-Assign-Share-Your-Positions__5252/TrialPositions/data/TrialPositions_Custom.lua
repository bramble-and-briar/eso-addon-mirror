-- TrialPositions_Custom.lua
-- User-created custom assignments for built-in trials. Built-in trial definitions
-- and their assignment logic remain owned by Data.lua and Core.lua.

TrialPositions = TrialPositions or {}
local TP = TrialPositions

local ROLE_ORDER = { "tank", "healer", "dps", "any" }
local ROLE_LABELS = { tank = "Tank", healer = "Healer", dps = "DD", any = "Any" }

-- Custom assignments have their own role model. Unlike built-in mechanics,
-- custom positions may explicitly accept any group role. Preserve that value
-- through loading, editing, import/export and SavedVariables normalization.
local function normalizeRequiredRole(role)
    if role == "tank" or role == "healer" or role == "dps" or role == "any" then
        return role
    end
    -- Historical custom positions defaulted to Any; do not silently narrow
    -- an absent or unknown custom role to DD.
    return "any"
end
local MISSING = "@Missing"

local customThemedFont = TP.GetThemedFont

local customPlainFont = TP.GetPlainThemedFont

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
    savedVariables.nextCustomMechanicId = math.max(
        1, math.floor(tonumber(savedVariables.nextCustomMechanicId) or 1))

    -- Repair imported/legacy SavedVariables once per loaded data set. Normal
    -- getters still check the root tables, but no longer rescan every mechanic
    -- and assignment on each UI refresh. Internal write paths create valid rows.
    if normalizedSavedVariables == savedVariables
        and normalizedCustomMechanics == savedVariables.customMechanics
        and normalizedCustomAssignments == savedVariables.customAssignments
        and normalizedCustomAssignmentTrash == savedVariables.customAssignmentTrash then
        return true
    end

    -- Keep only the 20 most recently deleted custom assignments in the Bin.
    while #TP.SV.customAssignmentTrash > 20 do
        table.remove(TP.SV.customAssignmentTrash)
    end

    -- SavedVariables are local input and may be incomplete after an interrupted
    -- write or manual edit. Compact the expected array shape before any consumer
    -- uses ipairs or indexes a row. Valid table entries retain their contents.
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

    -- Normalize the nested saved assignment map and its per-position rows.
    for trialKey, mechanics in pairs(TP.SV.customAssignments) do
        if type(mechanics) ~= "table" then
            TP.SV.customAssignments[trialKey] = {}
        else
            for mechanicId, assignments in pairs(mechanics) do
                if type(assignments) ~= "table" then
                    mechanics[mechanicId] = nil
                else
                    local compact = {}
                    for _, index in ipairs(numericKeys(assignments)) do
                        local assignment = assignments[index]
                        if type(assignment) == "table" then
                            if type(assignment.name) ~= "string" or assignment.name == "" then
                                assignment.name = MISSING
                            end
                            -- Legacy `override` meant both a manually retained
                            -- assignment and an explicit lock. Preserve both on
                            -- migration while keeping the new states independent.
                            local legacyOverride = assignment.override == true
                            if assignment.manual == nil then
                                assignment.manual = legacyOverride
                            elseif type(assignment.manual) ~= "boolean" then
                                assignment.manual = false
                            end
                            if assignment.locked == nil then
                                assignment.locked = legacyOverride
                            elseif type(assignment.locked) ~= "boolean" then
                                assignment.locked = false
                            end
                            -- RC.1 could persist manual=true without locked.
                            -- Promote those existing hand-placed rows while
                            -- loading SavedVariables, before any UI reads them.
                            if assignment.manual == true and assignment.locked == false then
                                assignment.locked = true
                            end
                            if assignment.name == MISSING then
                                assignment.manual = false
                                assignment.locked = false
                            end
                            assignment.override = nil
                            compact[#compact + 1] = assignment
                        end
                    end
                    mechanics[mechanicId] = compact
                end
            end
        end
    end

    -- Current releases no longer use a separate boss/section field. Reserve
    -- existing IDs first so repairing an earlier damaged row cannot steal an ID
    -- belonging to a later valid mechanic in another trial.
    local reservedMechanicIds = {}
    for _, mechanics in pairs(TP.SV.customMechanics) do
        for _, mechanic in ipairs(mechanics) do
            local id = mechanic.id
            if type(id) == "string" and id ~= "" then reservedMechanicIds[id] = true end
        end
    end

    local usedMechanicIds = {}
    for _, mechanics in pairs(TP.SV.customMechanics) do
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

            local sourcePositions = type(mechanic.positions) == "table" and mechanic.positions or {}
            local normalizedPositions = {}
            for _, positionIndex in ipairs(numericKeys(sourcePositions)) do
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
            mechanic.positions = normalizedPositions
        end
    end

    normalizedSavedVariables = savedVariables
    normalizedCustomMechanics = savedVariables.customMechanics
    normalizedCustomAssignments = savedVariables.customAssignments
    normalizedCustomAssignmentTrash = savedVariables.customAssignmentTrash
    return true
end

local function makeId(prefix, counterName)
    local number = tonumber(TP.SV[counterName]) or 1
    while true do
        local candidate = prefix .. tostring(number)
        local exists = false
        if prefix == "mechanic_" then
            for _, mechanics in pairs(TP.SV.customMechanics or {}) do
                for _, mechanic in ipairs(mechanics or {}) do
                    if mechanic and mechanic.id == candidate then exists = true break end
                end
                if exists then break end
            end
        end
        number = number + 1
        if not exists then
            TP.SV[counterName] = number
            return candidate
        end
    end
end

local function splitTrialKey(trialKey)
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
    if kind == "zone" then
        local trial = TP.GetTrialData(value)
        if not trial then return nil end
        local name = GetZoneNameById(value)
        if type(name) ~= "string" or name == "" then name = trial.name end
        name = zo_strformat("<<C:1>>", name)
        return name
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
    for _, mechanic in ipairs(TP.GetCustomMechanics(trialKey)) do
        if mechanic and mechanic.id == mechanicId then return mechanic end
    end
    return nil
end

local function ensureAssignmentTable(trialKey, mechanic)
    TP.SV.customAssignments[trialKey] = TP.SV.customAssignments[trialKey] or {}
    local saved = TP.SV.customAssignments[trialKey][mechanic.id]
    if type(saved) ~= "table" then saved = {} end

    for index, position in ipairs(mechanic.positions or {}) do
        saved[index] = saved[index] or {}
        saved[index].position = position.name
        position.role = normalizeRequiredRole(position.role)
        saved[index].role = position.role -- required slot role
        if not saved[index].name then saved[index].name = MISSING end
        if saved[index].name == MISSING then saved[index].assignedRole = nil end
        local legacyOverride = saved[index].override == true
        if saved[index].manual == nil then
            saved[index].manual = legacyOverride
        elseif type(saved[index].manual) ~= "boolean" then
            saved[index].manual = false
        end
        if saved[index].locked == nil then
            saved[index].locked = legacyOverride
        elseif type(saved[index].locked) ~= "boolean" then
            saved[index].locked = false
        end
        -- Migrate RC.1 manual placements that were saved without a hard lock.
        -- Manual placement now consistently means the player is protected from
        -- further moves until the user explicitly unlocks the row.
        if saved[index].manual == true and saved[index].locked == false then
            saved[index].locked = true
        end
        if saved[index].name == MISSING then
            saved[index].manual = false
            saved[index].locked = false
        end
        saved[index].override = nil
    end
    for index = #saved, #(mechanic.positions or {}) + 1, -1 do saved[index] = nil end

    TP.SV.customAssignments[trialKey][mechanic.id] = saved
    return saved
end

local function getGroupPlayers()
    -- Automatic role-aware filling and shuffling use only players with a
    -- supported selected role. Explicit manual overrides use the full roster.
    local players = {}
    for _, member in ipairs(TP.GetGroupSnapshot().players) do
        if member.role then
            players[#players + 1] = {
                name = member.name,
                role = member.role,
                unitTag = member.unitTag,
            }
        end
    end
    return players
end

local function roleMatches(requiredRole, playerRole)
    local normalizedRole = normalizeRequiredRole(requiredRole)
    return normalizedRole == "any" or normalizedRole == playerRole
end

local function rolePriority(role)
    -- Fill role-specific positions before general Any positions, so an Any
    -- slot does not consume a Tank/Healer/DD needed by a dedicated slot.
    local normalizedRole = normalizeRequiredRole(role)
    if normalizedRole == "any" then return 3 end
    if normalizedRole == "dps" then return 2 end
    return 1
end

local function saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.SV.customAssignments[trialKey] = TP.SV.customAssignments[trialKey] or {}
    TP.SV.customAssignments[trialKey][mechanicId] = assignments
end

-- Move a complete custom assignment into the persistent 20-item Bin.
-- Both the definition and its saved player/position state are snapshotted.
function TP.DeleteCustomAssignmentToTrash(trialKey, mechanicId)
    if not ensureTables() or type(trialKey) ~= "string" or type(mechanicId) ~= "string" then
        return false, "Invalid custom assignment."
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
        return false, "The custom assignment could not be found."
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
        local base = TP.TrimText and TP.TrimText(baseTitle, maxBase) or string.sub(baseTitle, 1, maxBase)
        candidate = base .. suffixText
        suffix = suffix + 1
    end
    return candidate
end

local function restoreCustomAssignmentFromTrash(index, deferNormalization)
    if not ensureTables() then return false, "Saved data is not ready." end
    index = tonumber(index)
    if not index or index < 1 or index > #TP.SV.customAssignmentTrash or index % 1 ~= 0 then
        return false, "That Bin entry no longer exists."
    end

    local entry = TP.SV.customAssignmentTrash[index]
    if type(entry) ~= "table" or type(entry.trialKey) ~= "string"
        or type(entry.mechanic) ~= "table" then
        return false, "That Bin entry is damaged and cannot be restored."
    end
    if not TP.GetCustomTrialName(entry.trialKey) then
        return false, "The original trial is no longer available. The Bin entry was kept."
    end

    local mechanic = copyTable(entry.mechanic)
    if type(mechanic.positions) ~= "table" or #mechanic.positions == 0 then
        return false, "The saved assignment has no valid positions. The Bin entry was kept."
    end

    if type(mechanic.id) ~= "string" or mechanic.id == "" or customMechanicIdExists(mechanic.id) then
        mechanic.id = makeId("mechanic_", "nextCustomMechanicId")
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

    -- Restored Bin entries are user data and may come from older or damaged
    -- SavedVariables. Normalize a single restore before returning so callers
    -- never observe an unrepaired mechanic. Restore-all defers this until the
    -- batch is complete to avoid rescanning the complete data set per entry.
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
    if not ensureTables() then return false end
    index = tonumber(index)
    if not index or index < 1 or index > #TP.SV.customAssignmentTrash or index % 1 ~= 0 then
        return false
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
    -- Restore newest first. Each saved originalIndex was measured after earlier
    -- deletions, so this order reconstructs the original mechanic-list order.
    local index = 1
    while index <= #TP.SV.customAssignmentTrash do
        local ok = restoreCustomAssignmentFromTrash(index, true)
        if ok then
            restored = restored + 1 -- The next Bin item shifts into this index.
        else
            kept = kept + 1
            index = index + 1
        end
    end
    if restored > 0 then
        -- Normalize once after the batch rather than once per restored item.
        normalizedSavedVariables = nil
        ensureTables()
    end
    return restored, kept
end

function TP.AssignCustomMechanic(trialKey, mechanicId, silent, shuffle, avoidPrevious, unlockOverrides)
    if not ensureTables() then return nil end
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return nil end

    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local players = getGroupPlayers()
    if GetGroupSize() == 0 then
        -- A hard custom shuffle releases locks even without a current roster.
        -- Keep occupants as a reusable template; only Clear All removes them.
        if unlockOverrides then
            for _, assignment in ipairs(assignments) do
                assignment.locked = false
                assignment.manual = false
            end
        end
        saveCustomAssignments(trialKey, mechanicId, assignments)
        TP.lastCustomMechanicShown = mechanicId
        return TP.FormatPositions(assignments)
    end
    -- Keep automatic candidates role-filtered, but index the full roster so a
    -- manually placed or explicitly locked assignment with a temporarily unknown
    -- role can be preserved during an ordinary refresh.
    local byName = {}
    for _, player in ipairs(TP.GetGroupSnapshot().players) do
        byName[player.name] = player
    end

    local order = {}
    for index, position in ipairs(mechanic.positions) do table.insert(order, index) end
    table.sort(order, function(left, right)
        local leftPriority = rolePriority(mechanic.positions[left].role)
        local rightPriority = rolePriority(mechanic.positions[right].role)
        if leftPriority == rightPriority then return left < right end
        return leftPriority < rightPriority
    end)

    local used = {}
    local previousNames = {}
    for slotIndex, assignment in ipairs(assignments) do
        previousNames[slotIndex] = assignment.name
    end
    for _, slotIndex in ipairs(order) do
        local definition = mechanic.positions[slotIndex]
        local assignment = assignments[slotIndex]
        if unlockOverrides then assignment.locked = false end
        local current = assignment.name
        local player = current and byName[current] or nil
        local isLocked = assignment.locked == true and not unlockOverrides
        local keepManualPlacement = not shuffle and assignment.manual == true
        -- Manual placement is retained during ordinary refreshes but is not a
        -- hard lock: an unlocked shuffle may still move it. Explicit locks remain
        -- pinned when the shuffle's keep-lock option is enabled.
        local valid = player and (roleMatches(definition.role, player.role)
            or isLocked or keepManualPlacement) and not used[current]

        if shuffle and not isLocked then valid = false end
        if not valid then
            assignment.name = MISSING
            assignment.assignedRole = nil
            assignment.manual = false
            assignment.locked = false
            player = nil
        end

        if assignment.name ~= MISSING and player then
            used[player.name] = true
        elseif not avoidPrevious then
            if #players > 0 then
                local candidates = {}
                for _, candidate in ipairs(players) do
                    if not used[candidate.name] and roleMatches(definition.role, candidate.role) then
                        table.insert(candidates, candidate)
                    end
                end
                if shuffle then TP.ShuffleTable(candidates) end
                if candidates[1] then
                    assignment.name = candidates[1].name
                    assignment.manual = false
                    assignment.locked = false
                    used[candidates[1].name] = true
                end
            end
        end
        assignment.position = definition.name
        assignment.role = definition.role -- required slot role
        local currentPlayer = byName[assignment.name]
        if currentPlayer then
            assignment.assignedRole = currentPlayer.role
        else
            assignment.assignedRole = nil
        end
    end

    if avoidPrevious then
        local openSlots, candidates = {}, {}
        for _, slotIndex in ipairs(order) do
            local assignment = assignments[slotIndex]
            local keepManualPlacement = not shuffle and assignment.manual == true
            if not assignment.locked and not keepManualPlacement then
                openSlots[#openSlots + 1] = slotIndex
            end
        end
        for _, player in ipairs(players) do
            if not used[player.name] then candidates[#candidates + 1] = player end
        end
        local matched = TP.BuildShuffleAssignmentMap(openSlots, candidates, previousNames,
            function(slotIndex, candidate)
                return roleMatches(mechanic.positions[slotIndex].role, candidate.role)
            end)
        for _, slotIndex in ipairs(openSlots) do
            local assignment = assignments[slotIndex]
            local candidate = matched[slotIndex]
            assignment.name = candidate and candidate.name or MISSING
            assignment.assignedRole = candidate and candidate.role or nil
            assignment.manual = false
            assignment.locked = false
        end
    end

    saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.lastCustomMechanicShown = mechanicId

    local message = TP.FormatPositions(assignments)
    if not silent and TP.UI then TP.UI:PopulateMechanicList() end
    return message
end

function TP.OverrideCustomAssignment(trialKey, mechanicId, positionIndex, playerName, silent, lockDisplaced)
    local mechanic = findMechanic(trialKey, mechanicId)
    local definition = mechanic and mechanic.positions[positionIndex]
    if not definition then return false end

    local normalizedName = TP.NormalizeName(playerName)
    if type(normalizedName) ~= "string" or normalizedName == "" then
        TP.msg("Invalid player name for manual assignment.")
        return false
    end

    -- Manual custom assignment uses the same complete roster snapshot as the
    -- built-in manual picker. Role filtering belongs to automatic assignment;
    -- an explicit player choice is allowed to cross roles.
    local snapshot = TP.GetGroupSnapshot()
    local candidate = snapshot.byName[normalizedName]
    if not candidate then
        TP.msg("That player is no longer in the group.")
        return false
    end

    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local working = copyTable(assignments)
    local targetAssignment = working[positionIndex]
    if not targetAssignment then return false end

    if lockDisplaced then
        -- Drag-and-drop remains role-safe and respects the same player locks
        -- as built-in mechanics.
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
            TP.msg("The dragged player is no longer assigned to that position.")
            return false
        end

        local sourceAssignment = working[sourceIndex]
        if sourceAssignment.locked or targetAssignment.locked then
            TP.msg("Unlock both positions before moving a player.")
            return false
        end

        local displacedName = targetAssignment.name or MISSING
        if displacedName ~= MISSING then
            local displacedPlayer = snapshot.byName[displacedName]
            if not displacedPlayer then
                TP.msg("The target player is no longer in the group. The move was cancelled.")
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
        -- Reuse the same manual swap helper as built-in mechanics. A manual
        -- assignment locks every occupied row changed by the operation.
        local displacedName = targetAssignment.name or MISSING
        local displacedPlayerWillBeUnassigned = TP.ApplyManualAssignmentSwap(
            working, positionIndex, normalizedName)
        if displacedPlayerWillBeUnassigned == nil then return false end

        -- Refresh the actual-role metadata for every player still in the group.
        -- Offline entries keep their last saved role until normal roster refresh.
        for _, assignment in ipairs(working) do
            local member = assignment.name ~= MISSING and snapshot.byName[assignment.name] or nil
            if member then assignment.assignedRole = member.role end
        end
        if displacedPlayerWillBeUnassigned then
            TP.msg(displacedName .. " is now unassigned because no empty position was available.")
        end
    end

    -- Keep each group member in at most one position, even when repairing
    -- previously inconsistent SavedVariables through a manual operation.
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
    if not silent then TP.PrintCustomAssignments(trialKey, mechanicId) end
    return true
end

function TP.ClearCustomAssignment(trialKey, mechanicId, positionIndex)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local slot = assignments[positionIndex]
    if not TP.ClearAssignmentRow(slot) then return false end
    saveCustomAssignments(trialKey, mechanicId, assignments)
    if TP.UI then TP.UI:PopulateMechanicList() end
    return true
end

function TP.SetCustomAssignmentLock(trialKey, mechanicId, positionIndex, locked)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local assignment = assignments[positionIndex]
    if not assignment or assignment.name == MISSING then return end
    if not TP.SetAssignmentLockState(assignment, locked) then return false end
    saveCustomAssignments(trialKey, mechanicId, assignments)
    if TP.UI then TP.UI:PopulateMechanicList() end
end

function TP.PrintCustomAssignments(trialKey, mechanicId)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    TP.StartChatMessage(TP.FormatPositions(assignments), CHAT_CHANNEL_PARTY)
end

local function createLabel(parent, text, x, y, width, height, font, color, alignment, poolUI, poolKey)
    local label = poolUI and poolUI:AcquireListControl(parent, CT_LABEL, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_LABEL)
    label:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    label:SetDimensions(width, height)
    label:SetFont(customPlainFont(font or "ZoFontGame"))
    label:SetText(text or "")
    label:SetColor(unpack(color or {1, 1, 1, 1}))
    label:SetHorizontalAlignment(alignment or TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    return label
end

local function applyEditSelectionColor(edit, palette)
    if palette and palette.editSelection then
        edit:SetSelectionColor(unpack(palette.editSelection))
    end
end

local function createEditBox(parent, text, x, y, width, height, maxChars, poolUI, backdropPoolKey, editPoolKey)
    local palette = TP.UI and TP.UI:GetPalette() or nil
    local backdrop = poolUI and poolUI:AcquireListControl(parent, CT_BACKDROP, backdropPoolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    backdrop:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    backdrop:SetDimensions(width, height)
    backdrop:SetCenterColor(unpack(palette and palette.row or {0.12, 0.13, 0.16, 1}))
    backdrop:SetEdgeColor(unpack(palette and palette.rowEdge or {0.35, 0.37, 0.4, 1}))
    backdrop:SetEdgeTexture(nil, 1, 1, 1)
    local edit = poolUI and poolUI:AcquireListControl(parent, CT_EDITBOX, editPoolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_EDITBOX)
    edit:SetAnchor(TOPLEFT, parent, TOPLEFT, x + 5, y)
    edit:SetDimensions(width - 10, height)
    edit:SetFont(customPlainFont("ZoFontGame"))
    -- A pooled edit box may still carry the previous row's text-change
    -- callback. Clear it before setting the new value; the caller installs
    -- the current callback after this helper returns.
    edit:SetHandler("OnTextChanged", nil)
    edit:SetText(text or "")
    edit:SetMaxInputChars(maxChars or 100)
    edit:SetMouseEnabled(true)
    edit:SetKeyboardEnabled(true)
    edit:SetEditEnabled(true)
    edit:SetColor(unpack(palette and palette.text or {0.94, 0.95, 0.98, 1}))
    applyEditSelectionColor(edit, palette)
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    edit.background = backdrop
    return edit
end

local function createButton(parent, text, x, y, width, height, callback, poolUI, poolKey)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button:SetMouseEnabled(true)
    local palette = TP.UI and TP.UI:GetPalette() or nil
    local bg = button.bg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        button.bg = bg
    end
    bg:SetCenterColor(unpack(palette and palette.row or {0.16, 0.17, 0.20, 1}))
    bg:SetEdgeColor(unpack(palette and palette.rowEdge or {0.35, 0.37, 0.4, 1}))
    bg:SetEdgeTexture(nil, 1, 1, 1)
    if button.SetClickSound then button:SetClickSound("Click") end
    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    label:SetAnchorFill(button)
    label:SetFont(customPlainFont("ZoFontGame"))
    label:SetText(text)
    label:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    label:SetColor(unpack(palette and palette.text or {0.9, 0.92, 0.96, 1}))

    -- Keep all custom-dialog buttons consistent with the active add-on theme.
    -- This shared hover treatment covers Create, Import, Export and editor/dialog
    -- actions, instead of leaving these controls visually inert.
    button:SetHandler("OnMouseEnter", function(control)
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
        if not currentPalette then return end
        control.bg:SetCenterColor(unpack(currentPalette.hoverRow or currentPalette.row))
        control.bg:SetEdgeColor(unpack(currentPalette.hoverEdge or currentPalette.rowEdge))
        control.label:SetColor(unpack(currentPalette.hoverText or currentPalette.text))
    end)
    button:SetHandler("OnMouseExit", function(control)
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
        if not currentPalette then return end
        control.bg:SetCenterColor(unpack(currentPalette.row))
        control.bg:SetEdgeColor(unpack(currentPalette.rowEdge))
        control.label:SetColor(unpack(currentPalette.text))
    end)
    button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and callback then callback() end
    end)
    return button
end

local function applyWindowPalette(window, titleText, windowWidth, windowHeight)
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or 480
    windowHeight = tonumber(windowHeight) or 520
    window:SetHidden(true)
    window:SetDimensions(windowWidth, windowHeight)
    window:SetMovable(true)
    window:SetMouseEnabled(true)
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local bg = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    bg:SetAnchorFill(window)
    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(bg, palette.background, palette.backgroundEdge)
    else
        bg:SetCenterColor(unpack(palette.background))
        bg:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    bg:SetEdgeTexture(nil, 1, 1, 1)
    window.bg = bg

    local header = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    header:SetDimensions(windowWidth, 36)
    header:SetAnchor(TOPLEFT, window, TOPLEFT, 0, 0)
    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(header, palette.header, palette.headerEdge)
    else
        header:SetCenterColor(unpack(palette.header))
        header:SetEdgeColor(unpack(palette.headerEdge))
    end
    header:SetEdgeTexture(nil, 1, 1, 1)
    window.header = header
    window.headerLabel = createLabel(header, titleText, 14, 0, windowWidth - 28, 36, "ZoFontWinH4", palette.title)
    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    end
end

local function applySavedWindowOpacity(window)
    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    elseif window and window.SetAlpha then
        local opacity = TP.SV and tonumber(TP.SV.windowOpacity) or 90
        window:SetAlpha(math.max(10, math.min(100, opacity)) / 100)
    end
end

local function refreshWindowPalette(window, titleText, windowWidth, windowHeight)
    if not window then return end
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or (window.GetWidth and window:GetWidth()) or 480
    windowHeight = tonumber(windowHeight) or (window.GetHeight and window:GetHeight()) or 520
    window:SetDimensions(windowWidth, windowHeight)

    if not window.bg or not window.header then
        applyWindowPalette(window, titleText, windowWidth, windowHeight)
        return
    end

    if TP.UI and TP.UI.SetBackdropPalette then
        TP.UI:SetBackdropPalette(window.bg, palette.background, palette.backgroundEdge)
        TP.UI:SetBackdropPalette(window.header, palette.header, palette.headerEdge)
    else
        window.bg:SetCenterColor(unpack(palette.background))
        window.bg:SetEdgeColor(unpack(palette.backgroundEdge))
        window.header:SetCenterColor(unpack(palette.header))
        window.header:SetEdgeColor(unpack(palette.headerEdge))
    end
    window.header:SetDimensions(windowWidth, 36)
    if window.headerLabel then
        window.headerLabel:SetText(titleText or "")
        window.headerLabel:SetColor(unpack(palette.title))
        window.headerLabel:SetFont(customPlainFont("ZoFontWinH4"))
    end
end

local function refreshButtonBasePalette(button, palette)
    if not button or not palette then return end
    if button.bg then
        button.bg:SetCenterColor(unpack(palette.row))
        button.bg:SetEdgeColor(unpack(palette.rowEdge))
    end
    if button.label then button.label:SetColor(unpack(palette.text)) end
end

local function ensureDialogScrollContainer(window, controlName, x, y, width, height)
    if not window then return false, "The dialog is unavailable." end
    if not window.scrollViewport then
        local viewport = WINDOW_MANAGER:CreateControlFromVirtual(controlName, window, "ZO_ScrollContainer")
        if not viewport then return false, "The scroll container could not be created." end
        ZO_Scroll_Initialize(viewport)
        viewport.useScrollbar = true
        viewport.scrollIndicatorEnabled = false
        viewport.useFadeGradient = false

        local scrollArea = viewport.GetNamedChild and viewport:GetNamedChild("Scroll") or nil
        local scrollChild = scrollArea and scrollArea.GetNamedChild
            and scrollArea:GetNamedChild("ScrollChild") or nil
        if not scrollChild and viewport.GetNamedChild then
            scrollChild = viewport:GetNamedChild("ScrollChild")
        end
        if not scrollArea or not scrollChild then
            viewport:SetHidden(true)
            return false, "The scroll content area could not be initialized."
        end
        window.scrollViewport = viewport
        window.scrollArea = scrollArea
        window.scrollChild = scrollChild
        if scrollChild.GetParent and scrollChild.SetParent and scrollChild:GetParent() ~= scrollArea then
            scrollChild:SetParent(scrollArea)
        end
        if scrollChild.ClearAnchors then scrollChild:ClearAnchors() end
        scrollChild:SetAnchor(TOPLEFT, scrollArea, TOPLEFT, 0, 0)
    end

    local viewport = window.scrollViewport
    viewport:ClearAnchors()
    viewport:SetAnchor(TOPLEFT, window, TOPLEFT, x, y)
    viewport:SetDimensions(width, height)
    viewport:SetHidden(false)
    viewport.useScrollbar = true -- Keep ESO's native scroll path enabled.
    viewport.scrollIndicatorEnabled = false
    viewport.useFadeGradient = false

    if TP.UI and TP.UI.ExpandScrollArea then
        TP.UI:ExpandScrollArea(viewport, window.scrollArea)
    end
    if TP.UI and TP.UI.InstallHiddenScrollbarHooksFor then
        TP.UI:InstallHiddenScrollbarHooksFor(viewport, window.scrollArea)
    end
    window.scrollChild:SetDimensions(width, height)
    return true
end

local function resetDialogScroll(viewport)
    if viewport then
        ZO_Scroll_ResetToTop(viewport)
        ZO_Scroll_UpdateScrollBar(viewport, true)
    end
end

local function getAssignmentTrialOptions()
    local options = {}
    for _, item in ipairs(TP.GetSortedTrialZones and TP.GetSortedTrialZones() or {}) do
        table.insert(options, {
            key = "zone:" .. tostring(item.zoneId),
            name = item.name,
            label = item.name,
            zoneId = tonumber(item.zoneId),
            kind = "builtin",
        })
    end
    return options
end

local function getSuggestedAssignmentTrialKey()
    local UI = TP.UI
    local currentZoneId = UI and UI.GetSelectedZoneId and UI:GetSelectedZoneId()
        or TP.GetCurrentPlayerTrialZoneId()
    if currentZoneId and TP.GetTrialData(currentZoneId) then
        return "zone:" .. tostring(currentZoneId)
    end
    local savedKey = UI and UI.myAssignmentsTrialKey
    if savedKey and TP.GetCustomTrialName(savedKey) then return savedKey end
    local options = getAssignmentTrialOptions()
    return options[1] and options[1].key or nil
end

local function hideAssignmentTrialMenu(editor)
    editor.trialMenuOpen = false
    if editor.trialMenu then editor.trialMenu:SetHidden(true) end
end

local function updateAssignmentTrialMenuRow(row)
    if not row or not row.button then return end
    local palette = row.palette
    local bgColor, edgeColor, textColor
    if row.isHovered then
        bgColor, edgeColor, textColor = palette.hoverRow, palette.hoverEdge, palette.hoverText
    elseif row.isSelected then
        bgColor, edgeColor, textColor = palette.activeRow, palette.activeEdge, palette.activeText
    else
        bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
    end
    row.bg:SetCenterColor(unpack(bgColor))
    row.bg:SetEdgeColor(unpack(edgeColor))
    row.label:SetColor(unpack(textColor))
    row.marker:SetColor(unpack(palette.activeMark))
    row.marker:SetHidden(not row.isSelected)
end

local function ensureAssignmentTrialMenu(editor)
    if editor.trialMenu then return editor.trialMenu end

    local dropdown = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsAssignmentTrialDropdown")
    dropdown:SetDimensions(444, 10)
    dropdown:SetHidden(true)
    dropdown:SetMovable(false)
    dropdown:SetMouseEnabled(true)
    dropdown:SetClampedToScreen(true)
    if dropdown.SetDrawTier and DT_MEDIUM then dropdown:SetDrawTier(DT_MEDIUM) end
    if dropdown.SetDrawLayer and DL_OVERLAY then dropdown:SetDrawLayer(DL_OVERLAY) end
    if dropdown.SetDrawLevel then dropdown:SetDrawLevel(9101) end

    local bg = WINDOW_MANAGER:CreateControl(nil, dropdown, CT_BACKDROP)
    bg:SetAnchorFill(dropdown)
    bg:SetDrawLevel(0)
    bg:SetEdgeTexture(nil, 1, 1, 1)

    dropdown.bg = bg
    dropdown.rows = {}
    editor.trialMenu = dropdown
    if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(dropdown) end

    local fragment = ZO_HUDFadeSceneFragment:New(dropdown, nil, 0)
    fragment:SetConditional(function()
        return editor.trialMenuOpen == true and not editor:IsHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    editor.trialMenuFragment = fragment

    return dropdown
end

local function ensureAssignmentTrialMenuRow(editor, index)
    local dropdown = ensureAssignmentTrialMenu(editor)
    local row = dropdown.rows[index]
    if row then return row end

    row = {}
    row.button = WINDOW_MANAGER:CreateControl(nil, dropdown, CT_BUTTON)
    row.button:SetDimensions(432, 25)
    row.button:SetMouseEnabled(true)
    if row.button.SetClickSound then row.button:SetClickSound("Click") end
    row.button:SetDrawLevel(2)

    row.bg = WINDOW_MANAGER:CreateControl(nil, row.button, CT_BACKDROP)
    row.bg:SetAnchorFill(row.button)
    row.bg:SetDrawLevel(0)
    row.bg:SetEdgeTexture(nil, 1, 1, 1)

    row.marker = WINDOW_MANAGER:CreateControl(nil, row.button, CT_LABEL)
    row.marker:SetDimensions(14, 25)
    row.marker:SetAnchor(LEFT, row.button, LEFT, 5, 0)
    row.marker:SetFont(customThemedFont("BOLD_FONT", 11))
    row.marker:SetText("◆")
    row.marker:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.marker:SetDrawLevel(3)

    row.label = WINDOW_MANAGER:CreateControl(nil, row.button, CT_LABEL)
    row.label:SetAnchor(LEFT, row.marker, RIGHT, 3, 0)
    row.label:SetAnchor(RIGHT, row.button, RIGHT, -6, 0)
    row.label:SetFont(customThemedFont("BOLD_FONT", 13))
    row.label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    row.label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    row.label:SetDrawLevel(3)

    row.button:SetHandler("OnMouseEnter", function()
        row.isHovered = true
        updateAssignmentTrialMenuRow(row)
    end)
    row.button:SetHandler("OnMouseExit", function()
        row.isHovered = false
        updateAssignmentTrialMenuRow(row)
    end)
    row.button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        if not row.zoneId then return end
        editor.trialKey = "zone:" .. tostring(row.zoneId)
        if editor.trialButton and editor.trialButton.label then
            editor.trialButton.label:SetText(row.name .. "  v")
        end
        hideAssignmentTrialMenu(editor)
    end)

    dropdown.rows[index] = row
    return row
end

local function showAssignmentTrialMenu(anchor, editor)
    local ui = TP.UI
    if not anchor or not editor or not ui then return end
    -- UI is stored on TP.UI; it is not a global named UI. Guard each optional
    -- popup helper so the editor remains usable during initialization/reload.
    if ui.HideThemedMenu then ui:HideThemedMenu() end
    if ui.HidePlayerAssignmentDropdown then ui:HidePlayerAssignmentDropdown() end
    if ui.HideTrialDropdown then ui:HideTrialDropdown() end
    local dropdown = ensureAssignmentTrialMenu(editor)
    if editor.trialMenuOpen and not dropdown:IsHidden() then
        hideAssignmentTrialMenu(editor)
        return
    end

    local trials = TP.GetSortedTrialZones and TP.GetSortedTrialZones() or {}
    if #trials == 0 then return end

    local palette = ui:GetPalette()
    local width = anchor.GetWidth and anchor:GetWidth() or 444
    local padding, rowHeight, rowGap = 6, 25, 1
    local rowStep = rowHeight + rowGap
    local popupHeight = (#trials * rowStep) - rowGap + (padding * 2)
    if ui.SetBackdropPalette then
        ui:SetBackdropPalette(dropdown.bg, palette.background, palette.backgroundEdge)
    else
        dropdown.bg:SetCenterColor(unpack(palette.background))
        dropdown.bg:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    dropdown:SetDimensions(width, popupHeight)

    for index, trial in ipairs(trials) do
        local row = ensureAssignmentTrialMenuRow(editor, index)
        row.palette = palette
        row.zoneId = tonumber(trial.zoneId)
        row.name = trial.name
        row.isHovered = false
        row.isSelected = editor.trialKey == ("zone:" .. tostring(trial.zoneId))
        row.button:ClearAnchors()
        row.button:SetAnchor(TOPLEFT, dropdown, TOPLEFT, padding, padding + ((index - 1) * rowStep))
        row.button:SetDimensions(width - (padding * 2), rowHeight)
        row.label:SetText(trial.name)
        row.button:SetHidden(false)
        updateAssignmentTrialMenuRow(row)
    end

    for index = #trials + 1, #dropdown.rows do
        dropdown.rows[index].button:SetHidden(true)
    end

    dropdown:ClearAnchors()
    local screenHeight = GuiRoot and GuiRoot.GetHeight and GuiRoot:GetHeight() or 0
    local anchorBottom = anchor.GetBottom and anchor:GetBottom() or nil
    local menuScale = ui.GetMenuScalePercent and (ui:GetMenuScalePercent() / 100) or 1
    if screenHeight > 0 and anchorBottom and anchorBottom + (popupHeight * menuScale) + 4 > screenHeight then
        dropdown:SetAnchor(BOTTOMLEFT, anchor, TOPLEFT, 0, -3)
    else
        dropdown:SetAnchor(TOPLEFT, anchor, BOTTOMLEFT, 0, 3)
    end

    if ui.GetWindowRootAlpha then
        dropdown:SetAlpha(ui:GetWindowRootAlpha())
    else
        local opacity = TP.SV and tonumber(TP.SV.windowOpacity) or 90
        dropdown:SetAlpha(math.max(10, math.min(100, opacity)) / 100)
    end
    editor.trialMenuOpen = true
    dropdown:SetHidden(false)
end

local function remapSavedCustomAssignmentsForPositionOrder(trialKey, mechanic, newPositions)
    if not mechanic or not mechanic.id or not TP.SV or type(TP.SV.customAssignments) ~= "table" then return end
    local trialAssignments = TP.SV.customAssignments[trialKey]
    local oldAssignments = trialAssignments and trialAssignments[mechanic.id]
    if type(oldAssignments) ~= "table" then return end

    -- Keep assigned players attached to the same named position when its row
    -- moves. Duplicate position names are mapped in their original order.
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

        -- If a user renamed a position without moving it, preserve its slot's
        -- current assignment by falling back to the same old row index.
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

local function openMechanicEditor(trialKey, mechanic)
    local UI = TP.UI
    if not UI then return end
    local editor = TP.CustomMechanicEditor
    if not mechanic and not trialKey and editor and not editor:IsHidden()
        and not editor.mechanicId then
        editor:SetHidden(true)
        return
    end
    if not editor then
        editor = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomMechanicEditor")
        applyWindowPalette(editor, "CREATE CUSTOM ASSIGNMENT", 480, 560)
        TP.CustomMechanicEditor = editor
        if UI.RegisterScalableMenu then UI:RegisterScalableMenu(editor) end
        editor:SetHandler("OnHide", function()
            hideAssignmentTrialMenu(editor)
            if UI.HideThemedMenuForParent then
                UI:HideThemedMenuForParent(editor)
            end
        end)
    end
    hideAssignmentTrialMenu(editor)
    refreshWindowPalette(editor, mechanic and "EDIT CUSTOM ASSIGNMENT" or "CREATE CUSTOM ASSIGNMENT", 480, 560)
    -- Reuse the editor's controls across openings instead of leaving hidden
    -- controls attached to the UI tree after each edit session.
    UI:BeginListControlReuse()
    for _, control in ipairs(editor.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    editor.controls = {}
    editor.rows = {}
    applySavedWindowOpacity(editor)
    editor:SetHidden(false)
    editor:SetDimensions(480, 560)

    local palette = UI:GetPalette()
    local values = mechanic and copyTable(mechanic) or {
        title = "", positions = {{name = "", role = "dps"}}
    }
    local initialTrialKey = trialKey or getSuggestedAssignmentTrialKey()
    if not initialTrialKey or not TP.GetCustomTrialName(initialTrialKey)
        or not splitTrialKey(initialTrialKey) or select(1, splitTrialKey(initialTrialKey)) ~= "zone" then
        editor:SetHidden(true)
        TP.msg("Select a built-in trial before adding a custom assignment.")
        return
    end

    editor.trialKey = initialTrialKey
    editor.sourceTrialKey = trialKey
    editor.mechanicId = mechanic and mechanic.id or nil
    editor.positionValues = values.positions or {}

    local selectedTrialLabel = TP.GetCustomTrialName(initialTrialKey) or "Select Trial"

    table.insert(editor.controls, createLabel(editor, "TRIAL", 18, 48, 80, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorTrialLabel"))
    editor.trialButton = createButton(editor, selectedTrialLabel .. "  v", 18, 70, 444, 28, function()
        if editor.mechanicId then
            TP.msg("The trial is fixed while editing an existing assignment.")
            return
        end
        showAssignmentTrialMenu(editor.trialButton, editor)
    end, UI, "editorTrialButton")
    table.insert(editor.controls, editor.trialButton)

    table.insert(editor.controls, createLabel(editor, "ASSIGNMENT NAME", 18, 108, 200, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorAssignmentNameLabel"))
    editor.titleEdit = createEditBox(editor, values.title, 18, 130, 310, 28, 64,
        UI, "editorTitleBackdrop", "editorTitleEditBox")
    table.insert(editor.controls, editor.titleEdit.background)
    table.insert(editor.controls, editor.titleEdit)
    table.insert(editor.controls, createLabel(editor,
        "POSITIONS — ONE PLAYER PER ROW; CHOOSE ROLE; ↑/↓ TO REORDER",
        18, 166, 440, 22, "ZoFontGameSmall", palette.section, nil, UI, "editorPositionsHelpLabel"))

    local function syncPositionValues()
        for index, row in ipairs(editor.rows or {}) do
            local value = editor.positionValues[index]
            if value and row.edit and row.edit.GetText then
                value.name = row.edit:GetText() or value.name or ""
            end
        end
    end

    local function getTemplatePositions(sourcePositions, roleSlots)
        local slotRoles = {}
        for roleName, slots in pairs(roleSlots or {}) do
            if type(slots) == "table" then
                for _, slotIndex in ipairs(slots) do
                    if type(slotIndex) == "number" then slotRoles[slotIndex] = roleName end
                end
            end
        end

        local copied = {}
        for index, sourcePosition in ipairs(sourcePositions or {}) do
            local name = type(sourcePosition) == "table" and sourcePosition.name or sourcePosition
            name = TP.TrimText(type(name) == "string" and name or "", 48)
            if name == "" then name = "Position " .. tostring(index) end
            local role = type(sourcePosition) == "table" and sourcePosition.role or slotRoles[index]
            -- Built-in mechanics without explicit role metadata use DD as the
            -- sensible default; explicit Tank/Healer slots remain intact.
            if role ~= "tank" and role ~= "healer" and role ~= "dps" and role ~= "any" then
                role = "dps"
            end
            copied[#copied + 1] = {name = name, role = role}
        end
        return copied
    end

    local function showTemplateMenu(anchor)
        local zoneId = TP.GetCustomTrialZoneId(editor.trialKey)
        local trial = zoneId and TP.GetTrialData(zoneId)
        if not trial then
            TP.msg("Select a trial before choosing a template.")
            return
        end

        local entries = {}
        local function addTemplateEntry(label, source, includeRoleSlots)
            entries[#entries + 1] = {
                label = label,
                callback = function()
                    local roleSlots = includeRoleSlots
                        and source.assignment and source.assignment.roleSlots or nil
                    local copied = getTemplatePositions(source.positions, roleSlots)
                    if #copied == 0 then TP.msg("This template has no positions.") return end
                    if #copied > 12 then
                        TP.msg("This template has more than 12 positions and cannot be copied.")
                        return
                    end
                    editor.positionValues = copied
                    if editor.rebuildRows then editor.rebuildRows(true) end
                end,
            }
        end

        for _, mechanicKey in ipairs(TP.GetMechanicOrder(zoneId) or {}) do
            local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
            if definition and type(definition.positions) == "table" then
                addTemplateEntry("Built-in: " .. tostring(mechanicKey), definition, true)
            end
        end

        for _, mechanic in ipairs(TP.GetCustomMechanics(editor.trialKey)) do
            if mechanic and type(mechanic.positions) == "table" then
                addTemplateEntry("Custom: " .. tostring(mechanic.title or "Untitled"), mechanic)
            end
        end

        if #entries == 0 then
            TP.msg("No saved templates are available for this trial.")
            return
        end
        UI:ShowThemedMenu(anchor, entries, {width = 260, parentWindow = editor})
    end

    local templateButton
    templateButton = createButton(editor, "Copy Template", 338, 130, 124, 28, function()
        showTemplateMenu(templateButton)
    end, UI, "editorCopyTemplateButton")
    table.insert(editor.controls, templateButton)

    local rebuildRows
    rebuildRows = function(skipSync)
        if not skipSync then syncPositionValues() end
        for _, row in ipairs(editor.rows or {}) do
            for _, control in ipairs(row.controls) do control:SetHidden(true) end
        end
        editor.rows = {}
        UI:BeginListControlReuse()
        editor.controls = {}
        for _, control in ipairs(editor.baseControls or {}) do
            table.insert(editor.controls, control)
        end
        local startY = 192
        for index, position in ipairs(editor.positionValues) do
            local positionIndex = index
            local rowPosition = position
            local y = startY + (positionIndex - 1) * 31
            local numberLabel = createLabel(editor, tostring(positionIndex) .. ".", 18, y, 20, 26,
                "ZoFontGameSmall", palette.section, TEXT_ALIGN_CENTER, UI, "editorPositionNumber")
            local edit = createEditBox(editor, rowPosition.name, 42, y, 235, 26, 48,
                UI, "editorPositionBackdrop", "editorPositionEditBox")
            edit:SetHandler("OnTextChanged", function(control)
                rowPosition.name = control:GetText() or ""
            end)
            local role = normalizeRequiredRole(rowPosition.role)
            rowPosition.role = role
            local roleButton
            roleButton = createButton(editor, ROLE_LABELS[role] .. "  v", 283, y, 98, 26, function()
                local roleEntries = {}
                for _, roleName in ipairs(ROLE_ORDER) do
                    local selectedRole = roleName
                    table.insert(roleEntries, {
                        label = ROLE_LABELS[selectedRole],
                        selected = selectedRole == role,
                        callback = function()
                            role = selectedRole
                            rowPosition.role = role
                            roleButton.label:SetText(ROLE_LABELS[role] .. "  v")
                        end,
                    })
                end
                UI:ShowThemedMenu(roleButton, roleEntries, {width = 150, parentWindow = editor})
            end, UI, "editorPositionRoleButton")
            local upButton = createButton(editor, "↑", 385, y, 24, 26, function()
                if positionIndex <= 1 then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex - 1] =
                    editor.positionValues[positionIndex - 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionUpButton")
            local downButton = createButton(editor, "↓", 411, y, 24, 26, function()
                if positionIndex >= #editor.positionValues then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex + 1] =
                    editor.positionValues[positionIndex + 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionDownButton")
            if upButton.SetEnabled then upButton:SetEnabled(positionIndex > 1) end
            if downButton.SetEnabled then downButton:SetEnabled(positionIndex < #editor.positionValues) end
            local removeButton = createButton(editor, "X", 439, y, 30, 26, function()
                if #editor.positionValues <= 1 then
                    TP.msg("A custom assignment needs at least one position.")
                    return
                end
                syncPositionValues()
                table.remove(editor.positionValues, positionIndex)
                rebuildRows(true)
            end, UI, "editorPositionRemoveButton")
            table.insert(editor.rows, {controls = {numberLabel, edit, edit.background, roleButton,
                upButton, downButton, removeButton}, edit = edit})
            table.insert(editor.controls, numberLabel)
            table.insert(editor.controls, edit.background)
            table.insert(editor.controls, edit)
            table.insert(editor.controls, roleButton)
            table.insert(editor.controls, upButton)
            table.insert(editor.controls, downButton)
            table.insert(editor.controls, removeButton)
        end
        editor:SetDimensions(480, math.max(560, startY + #editor.positionValues * 31 + 120))
        editor.addButton:ClearAnchors()
        editor.addButton:SetAnchor(TOPLEFT, editor, TOPLEFT, 18, startY + #editor.positionValues * 31 + 8)
        editor.saveButton:ClearAnchors()
        editor.saveButton:SetAnchor(TOPLEFT, editor, TOPLEFT, 276, startY + #editor.positionValues * 31 + 8)
        editor.cancelButton:ClearAnchors()
        editor.cancelButton:SetAnchor(TOPLEFT, editor, TOPLEFT, 366, startY + #editor.positionValues * 31 + 8)
    end
    editor.rebuildRows = rebuildRows

    editor.addButton = createButton(editor, "+ Add Position", 18, 0, 160, 28, function()
        if #editor.positionValues >= 12 then
            TP.msg("A trial group supports up to 12 player positions.")
            return
        end
        table.insert(editor.positionValues, {name = "", role = "dps"})
        rebuildRows()
    end, UI, "editorAddButton")
    editor.saveButton = createButton(editor, "Save", 276, 0, 82, 28, function()
        local title = TP.TrimText(editor.titleEdit:GetText(), 64)
        if title == "" then TP.msg("Enter a name for this custom assignment.") return end
        if not TP.GetCustomTrialName(editor.trialKey) then
            TP.msg("Select a valid trial for this custom assignment.")
            return
        end
        local positions = {}
        for _, row in ipairs(editor.rows) do
            local name = TP.TrimText(row.edit:GetText(), 48)
            if name == "" then TP.msg("Every position needs a name.") return end
            local originalIndex = #positions + 1
            local source = editor.positionValues[originalIndex]
            local role = normalizeRequiredRole(source and source.role)
            table.insert(positions, {name = name, role = role})
        end
        if #positions == 0 then TP.msg("Add at least one position.") return end

        local targetTrialKey = editor.trialKey
        local mechanics = TP.GetCustomMechanics(targetTrialKey)
        local saved
        if editor.mechanicId then
            saved = findMechanic(editor.sourceTrialKey or targetTrialKey, editor.mechanicId)
        end
        if not saved then
            saved = {id = makeId("mechanic_", "nextCustomMechanicId")}
            table.insert(mechanics, saved)
        end
        saved.title = title
        saved.boss = nil
        if editor.mechanicId then
            remapSavedCustomAssignmentsForPositionOrder(editor.sourceTrialKey or targetTrialKey, saved, positions)
        end
        saved.positions = positions
        hideAssignmentTrialMenu(editor)
        editor:SetHidden(true)
        UI.customLastMechanicId = saved.id
        UI:PopulateMechanicList()
        local organizer = TP.CustomAssignmentManagerWindow
        if organizer and organizer.refresh then organizer.refresh() end
    end, UI, "editorSaveButton")
    editor.cancelButton = createButton(editor, "Cancel", 366, 0, 82, 28, function()
        hideAssignmentTrialMenu(editor)
        editor:SetHidden(true)
    end, UI, "editorCancelButton")
    table.insert(editor.controls, editor.addButton)
    table.insert(editor.controls, editor.saveButton)
    table.insert(editor.controls, editor.cancelButton)
    editor.baseControls = {}
    for _, control in ipairs(editor.controls) do
        table.insert(editor.baseControls, control)
    end
    rebuildRows()
end

local function hexEncode(value)
    return (tostring(value or ""):gsub(".", function(char)
        return string.format("%02X", string.byte(char))
    end))
end

local function hexDecode(value)
    if type(value) ~= "string" or (#value % 2) ~= 0 or value:find("[^%x]") then return nil end
    return (value:gsub("(%x%x)", function(pair) return string.char(tonumber(pair, 16)) end))
end

-- This rolling checksum is a transfer-corruption check, not a cryptographic
-- signature or proof of who created the code. TPA imports contain plain,
-- bounded template data only; no imported text is executed as Lua.
local function customExportChecksum(value)
    local checksum = 0
    for index = 1, #value do
        checksum = (checksum * 31 + string.byte(value, index)) % 2147483647
    end
    return string.format("%08X", checksum)
end

local TPA_SEPARATOR = ";" -- Safe in ESO chat: unlike |, it cannot start rich-text markup.

local function appendMechanicExport(lines, mechanic)
    -- Keep the writer at least as strict as the importer. This prevents a
    -- damaged SavedVariables entry from producing a share code that TrialPositions
    -- itself would later reject.
    if type(mechanic) ~= "table" or type(mechanic.title) ~= "string" then
        return false, "An assignment contains invalid title data and could not be exported."
    end
    local title = TP.TrimText(mechanic.title, 64)
    local positions = mechanic.positions
    if title == "" or type(positions) ~= "table" or #positions < 1 or #positions > 12 then
        return false, "An assignment contains invalid position data and could not be exported."
    end

    table.insert(lines, "MECH" .. TPA_SEPARATOR .. hexEncode(title) .. TPA_SEPARATOR .. tostring(#positions))
    for index = 1, #positions do
        local position = positions[index]
        if type(position) ~= "table" or type(position.name) ~= "string" then
            return false, "An assignment contains an invalid position and could not be exported."
        end
        local positionName = TP.TrimText(position.name, 48)
        if positionName == "" then
            return false, "An assignment contains an empty position name and could not be exported."
        end
        table.insert(lines, "POS" .. TPA_SEPARATOR .. hexEncode(positionName) .. TPA_SEPARATOR .. normalizeRequiredRole(position.role))
    end
    return true
end

local function serializeMechanics(trialKey, onlyMechanicId)
    local trialName = TP.GetCustomTrialName(trialKey)
    if not trialName then return nil end
    local kind, value = splitTrialKey(trialKey)
    if kind ~= "zone" then return nil end

    -- TPA is the single current TrialPositions Assignment transfer format.
    -- Semicolons are used as field separators because pipes can start ESO
    -- texture markup (|t...|t) and corrupt codes shared through chat.
    local lines = {
        "TPA",
        "BUNDLE;1",
        "TRIAL;builtin;" .. tostring(value) .. ";" .. hexEncode(trialName),
    }
    local included = 0
    for _, mechanic in ipairs(TP.GetCustomMechanics(trialKey)) do
        if not onlyMechanicId or mechanic.id == onlyMechanicId then
            local appended, appendError = appendMechanicExport(lines, mechanic)
            if not appended then return nil, appendError end
            included = included + 1
            if included > 500 then
                return nil, "This trial contains too many assignments for one export code."
            end
        end
    end
    if included == 0 then return nil end
    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK;" .. customExportChecksum(payload)
    if #code > 50000 then
        return nil, "This export is too large for one code. Select fewer assignments and export them in multiple batches."
    end
    return code
end

local function serializeSelectedMechanics(selectedItems)
    if type(selectedItems) ~= "table" or #selectedItems == 0 then
        return nil, "Select at least one custom assignment to export."
    end

    local lines = {"TPA", "BUNDLE;1"}
    local grouped, groupOrder = {}, {}
    for _, item in ipairs(selectedItems) do
        if type(item) ~= "table" or type(item.trialKey) ~= "string" or type(item.mechanic) ~= "table" then
            return nil, "One of the selected assignments is no longer available. Refresh the export list and try again."
        end
        local kind, zoneId = splitTrialKey(item.trialKey)
        local trialName = TP.GetCustomTrialName(item.trialKey)
        if kind ~= "zone" or not trialName then
            return nil, "An assignment belongs to an unsupported trial. Nothing was exported."
        end
        local group = grouped[item.trialKey]
        if not group then
            group = {zoneId = zoneId, name = trialName, mechanics = {}}
            grouped[item.trialKey] = group
            table.insert(groupOrder, item.trialKey)
        end
        -- Do not silently duplicate a selected mechanic if an entry is repeated.
        local duplicate = false
        for _, current in ipairs(group.mechanics) do
            if current.id and current.id == item.mechanic.id then duplicate = true break end
        end
        if not duplicate then table.insert(group.mechanics, item.mechanic) end
    end

    local included = 0
    for _, trialKey in ipairs(groupOrder) do
        local group = grouped[trialKey]
        if #group.mechanics > 0 then
            table.insert(lines, "TRIAL;builtin;" .. tostring(group.zoneId) .. ";" .. hexEncode(group.name))
            for _, mechanic in ipairs(group.mechanics) do
                local appended, appendError = appendMechanicExport(lines, mechanic)
                if not appended then return nil, appendError end
                included = included + 1
                if included > 500 then
                    return nil, "This selection contains too many assignments for one export code. Select fewer assignments and export them in multiple batches."
                end
            end
        end
    end
    if included == 0 then return nil, "There are no valid assignments selected for export." end

    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK;" .. customExportChecksum(payload)
    if #code > 50000 then
        return nil, "This selection is too large for one export code. Select fewer assignments and export them in multiple batches."
    end
    return code
end

TP.ExportCustomMechanics = serializeMechanics
TP.ExportSelectedCustomMechanics = serializeSelectedMechanics

local function parseMechanicEntries(lines, index, stopAtTrial)
    local imported = {}
    while index <= #lines and not (stopAtTrial and (lines[index] or ""):match("^TRIAL;")) do
        local titleHex, countText = (lines[index] or ""):match("^MECH;([^;]*);(%d+)$")
        if not titleHex then
            return nil, index, "The export code contains an invalid mechanic entry."
        end
        local title = hexDecode(titleHex)
        local count = tonumber(countText)
        if not title or #title > 64 or TP.TrimText(title, 64) == "" or not count or count < 1 or count > 12 then
            return nil, index, "The export code contains invalid mechanic data."
        end
        index = index + 1

        local mechanic = {title = TP.TrimText(title, 64), positions = {}}
        for _ = 1, count do
            local positionHex, role = (lines[index] or ""):match("^POS;([^;]*);(%w+)$")
            local positionName = hexDecode(positionHex)
            local validRole = role == "tank" or role == "healer" or role == "dps" or role == "any"
            if not positionName or #positionName > 48 or TP.TrimText(positionName, 48) == "" or not validRole then
                return nil, index, "The export code contains an invalid position or role."
            end
            table.insert(mechanic.positions, {
                name = TP.TrimText(positionName, 48),
                role = role,
            })
            index = index + 1
        end
        table.insert(imported, mechanic)
        if #imported > 500 then
            return nil, index, "The export contains too many assignments."
        end
    end
    if #imported == 0 then return nil, index, "The export does not contain any assignments." end
    return imported, index
end

local function validateTrialIdentity(sourceKind, sourceZoneText, trialNameHex)
    if sourceKind ~= "builtin" and sourceKind ~= "custom" then
        return nil, "The export code has an invalid trial identity."
    end
    local sourceTrialName = hexDecode(trialNameHex)
    if not sourceTrialName or #sourceTrialName > 64 or TP.TrimText(sourceTrialName, 64) == "" then
        return nil, "The export code does not contain a valid trial name."
    end
    sourceTrialName = TP.TrimText(sourceTrialName, 64)

    local sourceZoneId
    if sourceZoneText and sourceZoneText ~= "" then
        sourceZoneId = tonumber(sourceZoneText)
        if not sourceZoneId or sourceZoneId < 1 or sourceZoneId ~= math.floor(sourceZoneId) then
            return nil, "The export code contains an invalid trial Zone ID."
        end
    end
    if sourceKind == "builtin" and not sourceZoneId then
        return nil, "The export code is missing the built-in trial Zone ID."
    end
    return {kind = sourceKind, name = sourceTrialName, zoneId = sourceZoneId}
end

local function parseCustomExport(text)
    if type(text) ~= "string" then
        return nil, "Paste a TrialPositions Assignment (TPA) code first."
    end
    -- Check the raw byte size before trimming/copying user input.
    if #text > 50000 then
        return nil, "The export code is too large. Check that the complete code was copied."
    end
    if TP.TrimText(text, 50001) == "" then
        return nil, "Paste a TrialPositions Assignment (TPA) code first."
    end

    -- TPA is the sole supported exchange format. User-facing names are
    -- hex-encoded and semicolon-delimited records remain intact in ESO chat.
    -- Newlines and chat-flattened whitespace are both accepted.
    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    text = text:gsub("\194\160", " ") -- non-breaking spaces from rich-text clients
    text = text:gsub("\226\128\139", "") -- zero-width spaces from copied messages
    text = text:gsub("^\239\187\191", "") -- optional UTF-8 BOM
    -- Discord may include Markdown fences when the whole message is copied.
    text = text:gsub("^%s*```[%w_-]*%s*", "")
    text = text:gsub("%s*```%s*$", "")

    local lines = {}
    for record in text:gmatch("%S+") do
        lines[#lines + 1] = record
    end
    local formatMarker = lines[1]
    if formatMarker ~= "TPA" and formatMarker ~= "TPCA4" then
        return nil, "This is not a valid TrialPositions Assignment (TPA) code. Only the current TPA format is supported."
    end

    local checkPattern = "^CHECK;([%x]+)$"
    local suppliedChecksum = (lines[#lines] or ""):match(checkPattern)
    if not suppliedChecksum or #suppliedChecksum ~= 8 then
        return nil, "The export is incomplete or has no valid checksum. Copy the full export code again."
    end
    table.remove(lines)
    local payload = table.concat(lines, "\n")
    if string.upper(suppliedChecksum) ~= customExportChecksum(payload) then
        return nil, "The export code failed its integrity check. It may have been cut off or changed while copying. Nothing was imported."
    end

    if lines[2] ~= "BUNDLE;1" then
        return nil, "The TPA multi-assignment bundle has an unsupported version."
    end
    local trials, seenZones = {}, {}
    local index, totalMechanics = 3, 0
    while index <= #lines do
        local parsedKind, sourceZoneText, trialNameHex = (lines[index] or ""):match("^TRIAL;([%a]+);([^;]*);([^;]*)$")
        if not parsedKind then return nil, "The TPA export contains an invalid trial section." end
        local identity, identityError = validateTrialIdentity(parsedKind, sourceZoneText, trialNameHex)
        if not identity then return nil, identityError end
        if identity.kind ~= "builtin" then
            return nil, "TPA exports currently support built-in trials only. Nothing was imported."
        end
        if seenZones[identity.zoneId] then
            return nil, "The TPA export contains the same trial more than once. Nothing was imported."
        end
        seenZones[identity.zoneId] = true
        index = index + 1
        local mechanics, nextIndex, mechanicError = parseMechanicEntries(lines, index, true)
        if not mechanics then return nil, mechanicError end
        identity.mechanics = mechanics
        index = nextIndex
        totalMechanics = totalMechanics + #mechanics
        if totalMechanics > 500 then return nil, "The TPA export contains too many assignments." end
        table.insert(trials, identity)
        if #trials > 30 then return nil, "The TPA export contains too many trial sections." end
    end
    if #trials == 0 then return nil, "The TPA export does not contain any trial sections." end
    -- TPCA4 remains accepted as an alias for the same semicolon-delimited
    -- payload, so codes created by the immediately preceding beta are not lost.
    -- New exports always use the cleaner TPA marker.
    return {format = "TPA", trials = trials}
end

local function findMatchingImportTrial(source)
    if source.kind == "custom" then
        return nil, nil, "unsupported_custom_trial"
    end
    if source.zoneId and TP.GetTrialData(source.zoneId) then
        local key = "zone:" .. tostring(source.zoneId)
        return key, TP.GetCustomTrialName(key)
    end
    return nil, nil, "missing"
end

local function importMechanics(text)
    local source, parseError = parseCustomExport(text)
    if not source then return false, parseError end

    -- Preflight every destination and every title before changing SavedVariables.
    -- A bundle is all-or-nothing: one unknown trial rejects the complete import.
    local plan, firstTrialKey, firstTrialName, totalImported = {}, nil, nil, 0
    for _, sourceTrial in ipairs(source.trials or {}) do
        local destinationTrialKey, destinationTrialName, matchStatus = findMatchingImportTrial(sourceTrial)
        if not destinationTrialKey then
            if matchStatus == "unsupported_custom_trial" then
                return false, "This export belongs to a user-created trial. TrialPositions supports custom assignments for built-in trials only. Nothing was imported."
            end
            return false, "No matching built-in trial was found for " .. sourceTrial.name
                .. ". Nothing was imported. No assignments from this bundle were imported."
        end

        if not firstTrialKey then
            firstTrialKey, firstTrialName = destinationTrialKey, destinationTrialName
        end
        local existing = TP.GetCustomMechanics(destinationTrialKey)
        local usedTitles = {}
        for _, current in ipairs(existing) do
            usedTitles[string.lower(current.title or "")] = true
        end
        local prepared = {}
        for _, incoming in ipairs(sourceTrial.mechanics or {}) do
            local imported = copyTable(incoming)
            local baseTitle = TP.TrimText(imported.title or "Imported Assignment", 44)
            local uniqueTitle, suffix = baseTitle, 2
            while usedTitles[string.lower(uniqueTitle)] do
                uniqueTitle = TP.TrimText(baseTitle, 36) .. " (Imported " .. tostring(suffix) .. ")"
                suffix = suffix + 1
            end
            usedTitles[string.lower(uniqueTitle)] = true
            imported.title = uniqueTitle
            imported.boss = nil
            imported.id = nil -- allocate globally unique IDs only when the complete bundle is validated
            table.insert(prepared, imported)
        end
        table.insert(plan, {trialKey = destinationTrialKey, mechanics = prepared})
        totalImported = totalImported + #prepared
    end

    -- Commit phase: every trial and mechanic has already passed validation.
    for _, trialPlan in ipairs(plan) do
        local target = TP.GetCustomMechanics(trialPlan.trialKey)
        for _, mechanic in ipairs(trialPlan.mechanics) do
            mechanic.id = makeId("mechanic_", "nextCustomMechanicId")
            table.insert(target, mechanic)
        end
    end
    return true, totalImported, firstTrialKey, firstTrialName, #plan
end

TP.ImportCustomMechanics = importMechanics

local function openTransferWindow(mode, exportText, trialKey, toggleSameMode)
    local transfer = TP.CustomTransferWindow
    if toggleSameMode and transfer and not transfer:IsHidden() and transfer.mode == mode then
        transfer:SetHidden(true)
        return
    end
    if not transfer then
        transfer = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomTransferWindow")
        applyWindowPalette(transfer,
            mode == "export" and "EXPORT CUSTOM ASSIGNMENTS" or "IMPORT CUSTOM ASSIGNMENTS", 600, 490)
        TP.CustomTransferWindow = transfer
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(transfer) end
    end
    for _, control in ipairs(transfer.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    transfer.controls = {}
    TP.UI:BeginListControlReuse()
    transfer:SetDimensions(600, 490)
    transfer.mode = mode
    refreshWindowPalette(transfer,
        mode == "export" and "EXPORT CUSTOM ASSIGNMENTS" or "IMPORT CUSTOM ASSIGNMENTS", 600, 490)
    applySavedWindowOpacity(transfer)
    transfer:SetHidden(false)
    local palette = TP.UI:GetPalette()
    local instruction = mode == "export"
        and "The code is selected. Press Ctrl+C to copy it, then close this window."
        or "Paste a TPA code from ESO chat or Discord. TPA exports are chat-safe; imports are all-or-nothing."
    local instructionLabel = createLabel(transfer, instruction, 18, 48, 560, 34,
        "ZoFontGameSmall", palette.text, nil, TP.UI, "transferInstructionLabel")
    table.insert(transfer.controls, instructionLabel)

    local edit = TP.UI:AcquireListControl(transfer, CT_EDITBOX, "transferEditBox")
    edit:SetAnchor(TOPLEFT, transfer, TOPLEFT, 18, 88)
    edit:SetDimensions(564, 330)
    edit:SetFont(customPlainFont("ZoFontGame"))
    edit:SetMaxInputChars(50000)
    edit:SetMultiLine(true)
    if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
    edit:SetMouseEnabled(true)
    edit:SetKeyboardEnabled(true)
    edit:SetEditEnabled(true)
    if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
    edit:SetColor(unpack(palette.text))
    applyEditSelectionColor(edit, palette)
    edit:SetText(exportText or "")
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    transfer.edit = edit
    table.insert(transfer.controls, edit)

    if mode == "export" then
        -- ESO does not expose a permitted add-on API for writing directly to
        -- the system clipboard. Keep the export code selected for the normal
        -- Ctrl+C action, and offer a truthful Select all helper instead of a
        -- misleading automated Copy button.
        local selectAllButton = createButton(transfer, "Select all", 390, 448, 104, 30, function()
            if edit.TakeFocus then edit:TakeFocus() end
            if edit.SelectAll then edit:SelectAll() end
        end, TP.UI, "transferSelectAllButton")
        local closeButton = createButton(transfer, "Close", 510, 448, 72, 30, function()
            transfer:SetHidden(true)
        end, TP.UI, "transferCloseButton")
        table.insert(transfer.controls, selectAllButton)
        table.insert(transfer.controls, closeButton)
        if edit.TakeFocus then edit:TakeFocus() end
        if edit.SelectAll then edit:SelectAll() end
    else
        local function focusImportedTrial(destinationTrialKey)
            local UI = TP.UI
            if not UI then return end
            local kind, value = splitTrialKey(destinationTrialKey)
            UI.myAssignmentsTrialKey = destinationTrialKey
            TP.SV.myAssignmentsTrialKey = destinationTrialKey
            if kind == "zone" then
                UI.selectedZoneId = value
                UI.zoneSelectionSource = "manual"
            end
        end

        local importMatchingButton = createButton(transfer, "Import", 412, 448, 92, 30, function()
            local ok, result, destinationTrialKey, destinationTrialName, trialCount = importMechanics(edit:GetText())
            if not ok then
                TP.msg(result)
                return
            end
            focusImportedTrial(destinationTrialKey)
            transfer:SetHidden(true)
            TP.UI:PopulateMechanicList()
            if (tonumber(trialCount) or 1) > 1 then
                TP.msg(tostring(result) .. " custom assignment(s) imported into " .. tostring(trialCount) .. " trials.")
            else
                TP.msg(tostring(result) .. " custom assignment(s) imported into " .. tostring(destinationTrialName) .. ".")
            end
        end, TP.UI, "transferImportButton")
        local cancelButton = createButton(transfer, "Cancel", 510, 448, 72, 30, function()
            transfer:SetHidden(true)
        end, TP.UI, "transferCancelButton")
        table.insert(transfer.controls, importMatchingButton)
        table.insert(transfer.controls, cancelButton)
    end
end

local function createRow(parent, text, y, palette, active, width, callback, poolUI, poolKey, x, subtitle)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    local hasSubtitle = type(subtitle) == "string" and subtitle ~= ""
    local rowHeight = hasSubtitle and 50 or 26
    button:SetDimensions(width or 260, rowHeight)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, tonumber(x) or 0, y)
    button:SetMouseEnabled(true)
    if button.SetClickSound then button:SetClickSound("Click") end

    local bg = button.rowBg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        button.rowBg = bg
    end
    bg:SetEdgeTexture(nil, 1, 1, 1)

    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    if hasSubtitle then
        label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 1)
        label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, -22)
    else
        label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 0)
        label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, 0)
    end
    label:SetFont(customPlainFont("ZoFontWinH4"))
    label:SetText(text)
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    local subtitleLabel = button.subtitleLabel
    if hasSubtitle then
        if not subtitleLabel then
            subtitleLabel = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
            button.subtitleLabel = subtitleLabel
        end
        if subtitleLabel.ClearAnchors then subtitleLabel:ClearAnchors() end
        subtitleLabel:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 25)
        subtitleLabel:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, -1)
        subtitleLabel:SetFont(customPlainFont("ZoFontGameSmall"))
        subtitleLabel:SetText(subtitle)
        subtitleLabel:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        subtitleLabel:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        subtitleLabel:SetHidden(false)
    elseif subtitleLabel then
        subtitleLabel:SetHidden(true)
    end

    button.tpRowActive = active == true
    button.tpRowHovered = false
    local function applyRowVisual(control, hovered)
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette() or palette
        if hovered then
            control.rowBg:SetCenterColor(unpack(currentPalette.hoverRow))
            control.rowBg:SetEdgeColor(unpack(currentPalette.hoverEdge))
            control.label:SetColor(unpack(currentPalette.hoverText))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.hoverText))
            end
        elseif control.tpRowActive then
            control.rowBg:SetCenterColor(unpack(currentPalette.activeRow))
            control.rowBg:SetEdgeColor(unpack(currentPalette.activeEdge))
            control.label:SetColor(unpack(currentPalette.activeText))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.activeText))
            end
        else
            control.rowBg:SetCenterColor(unpack(currentPalette.row))
            control.rowBg:SetEdgeColor(unpack(currentPalette.rowEdge))
            control.label:SetColor(unpack(currentPalette.text))
            if control.subtitleLabel and not control.subtitleLabel:IsHidden() then
                control.subtitleLabel:SetColor(unpack(currentPalette.section))
            end
        end
    end
    applyRowVisual(button, false)
    button:SetHandler("OnMouseEnter", function(self)
        self.tpRowHovered = true
        applyRowVisual(self, true)
    end)
    button:SetHandler("OnMouseExit", function(self)
        self.tpRowHovered = false
        applyRowVisual(self, false)
    end)
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if upInside and callback then callback(control, mouseButton) end
    end)
    return button
end

local function addAssignmentTabs(UI)
    if UI.customTabButtons then return end
    UI.customTabButtons = {}
    UI.activeTab = UI.activeTab or "builtIn"
    local contentViewport = UI.scrollViewport or UI.container
    contentViewport:ClearAnchors()
    contentViewport:SetAnchor(TOPLEFT, UI.window, TOPLEFT, 10, 66)

    local function applyTabAppearance(button, hovered)
        local palette = UI:GetPalette()
        local active = button.tab == UI.activeTab
        local bgColor, edgeColor, textColor
        if hovered then
            bgColor, edgeColor, textColor = palette.hoverRow, palette.hoverEdge, palette.hoverText
        elseif active then
            -- Selection is communicated through surface and border, not a
            -- different text token. Both tabs therefore follow Primary text.
            bgColor, edgeColor, textColor = palette.activeRow, palette.activeEdge, palette.text
        else
            bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
        end
        button.bg:SetCenterColor(unpack(bgColor))
        button.bg:SetEdgeColor(unpack(edgeColor))
        button.text:SetColor(unpack(textColor))
        -- Both tabs share the same font face, point size and primary text role.
        -- The active state is shown by its surface/border, not by a font-color swap.
        button.text:SetFont(customThemedFont("BOLD_FONT", 13))
    end

    local function addTab(label, tab, x, width)
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(width, 24)
        button:SetAnchor(TOPLEFT, UI.window, TOPLEFT, x, 40)
        button:SetMouseEnabled(true)
        -- Match the standard ESO click feedback used by assignment rows and
        -- other interactive controls. Both navigation tabs are built here.
        if button.SetClickSound then button:SetClickSound("Click") end
        local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        local text = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        text:SetAnchorFill(button)
        text:SetFont(customThemedFont("BOLD_FONT", 13))
        text:SetText(label)
        text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        button.bg, button.text, button.tab = bg, text, tab
        button:SetHandler("OnMouseEnter", function(self)
            applyTabAppearance(self, true)
        end)
        button:SetHandler("OnMouseExit", function(self)
            applyTabAppearance(self, false)
        end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
            if UI.activeTab == tab then return end

            -- Keep the MY ASSIGNMENTS position for the return trip, but never
            -- let either tab inherit the other tab's live scroll offset.
            if UI.activeTab == "builtIn" and tab == "custom" then
                UI:SaveMyAssignmentsScrollPosition()
            elseif UI.activeTab == "custom" and tab == "builtIn"
                and UI.CloseCustomAssignmentChildWindows then
                UI:CloseCustomAssignmentChildWindows()
            end

            UI.activeTab = tab
            UI:ResetMainListScrollPosition()
            UI:PopulateMechanicList()
        end)
        table.insert(UI.customTabButtons, button)
    end
    local tabLeft = 10
    local tabGap = 6
    local tabTotalWidth = 260
    local availableWidth = tabTotalWidth - tabGap
    local myAssignmentsWidth = math.floor(availableWidth * 2 / 3)
    local createNewWidth = availableWidth - myAssignmentsWidth
    addTab("MY ASSIGNMENTS", "builtIn", tabLeft, myAssignmentsWidth)
    addTab("CREATE NEW", "custom", tabLeft + myAssignmentsWidth + tabGap, createNewWidth)

    function UI:UpdateCustomTabAppearance()
        for _, button in ipairs(self.customTabButtons or {}) do
            applyTabAppearance(button, false)
        end
    end
    UI:UpdateCustomTabAppearance()
end

local function installTabOpacity(UI)
    if UI.customOpacityWrapperInstalled then return end
    local originalApplyOpacity = UI.ApplyOpacity
    UI.ApplyOpacity = function(self)
        originalApplyOpacity(self)
        local alpha = self.GetWindowRootAlpha and self:GetWindowRootAlpha() or 1
        for _, button in ipairs(self.customTabButtons or {}) do
            button:SetAlpha(alpha)
        end
    end
    UI.customOpacityWrapperInstalled = true
    UI:ApplyOpacity()
end

local function createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette)
    local mechanicId = mechanic.id
    local active = UI.customLastMechanicId == mechanicId
    local title = mechanic.title or "Untitled"

    local button = UI:AcquireListControl(UI.container, CT_BUTTON, "customAssignmentMechanicRow")
    button:SetDimensions(260, 31)
    button.tpPanelWidthMode = "full"
    button.tpScrollAnchorKey = "custom-row:" .. tostring(trialKey) .. ":" .. tostring(mechanicId)
    button.tpScrollAnchorY = y
    button.tpScrollAnchorHeight = 31
    button:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    button:SetMouseEnabled(true)
    if button.SetClickSound then button:SetClickSound("Click") end

    local rowBg = button.rowBg
    if not rowBg then
        rowBg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        rowBg:SetAnchorFill(button)
        button.rowBg = rowBg
    end
    rowBg:SetCenterColor(unpack(active and palette.activeRow or palette.row))
    rowBg:SetEdgeColor(unpack(active and palette.activeEdge or palette.rowEdge))
    rowBg:SetEdgeTexture(nil, 1, 1, 1)

    local activeMark = button.activeMark
    if not activeMark then
        activeMark = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        button.activeMark = activeMark
    end
    activeMark:SetDimensions(3, 20)
    if activeMark.ClearAnchors then activeMark:ClearAnchors() end
    activeMark:SetAnchor(LEFT, button, LEFT, 1, 0)
    activeMark:SetCenterColor(unpack(palette.activeMark))
    activeMark:SetEdgeColor(unpack(palette.activeMark))
    activeMark:SetHidden(not active)

    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 0)
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, active and -68 or -6, 0)
    label:SetFont(customThemedFont("BOLD_FONT", 15))
    if label.SetWrapMode and TEXT_WRAP_MODE_ELLIPSIS then
        label:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    label:SetText("•  " .. title)
    label:SetColor(unpack(active and palette.activeText or palette.text))
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

    if active and UI.ShowAssignmentChatAction then
        UI:ShowAssignmentShuffleAction(button, function(mouseButton)
            local unlockOverrides = mouseButton == MOUSE_BUTTON_INDEX_RIGHT
            TP.AssignCustomMechanic(trialKey, mechanicId, true, true, true, unlockOverrides)
            TP.lastMechanicShown = nil
            UI.customLastMechanicId = mechanicId
            UI:PopulateMechanicList()
        end, palette)
        UI:ShowAssignmentChatAction(button, function()
            TP.PrintCustomAssignments(trialKey, mechanicId)
        end, palette)
    end

    button:SetHandler("OnMouseEnter", function(self)
        self.rowBg:SetCenterColor(unpack(palette.hoverRow))
        self.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
        self.label:SetColor(unpack(palette.hoverText))
    end)
    button:SetHandler("OnMouseExit", function(self)
        local isSelected = UI.customLastMechanicId == mechanicId
        self.activeMark:SetHidden(not isSelected)
        self.rowBg:SetCenterColor(unpack(isSelected and palette.activeRow or palette.row))
        self.rowBg:SetEdgeColor(unpack(isSelected and palette.activeEdge or palette.rowEdge))
        self.label:SetColor(unpack(isSelected and palette.activeText or palette.text))
    end)

    -- Custom mechanic headers are left-click-only, matching built-in headers.
    -- Shuffle remains available through the dedicated shuffle icon (including
    -- its right-click reset action). Editing and deletion remain available from
    -- the Organize manager; position-row right-click actions are unchanged.
    button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if not upInside or mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
        -- Custom assignment selection calculates immediately, before the
        -- coordinator sees the new target during the following UI rebuild.
        -- Rebuild the passive-mode snapshot first, just like built-in selection.
        TP.InvalidateGroupSnapshot()
        TP.AssignCustomMechanic(trialKey, mechanicId, true, false)
        TP.lastMechanicShown = nil
        UI.customLastMechanicId = mechanicId
        UI:PopulateMechanicList()
    end)
    return button
end

local function getCustomRequiredRoleInfo(role)
    role = normalizeRequiredRole(role)
    if role == "tank" then return LFG_ROLE_TANK, ROLE_LABELS.tank end
    if role == "healer" then return LFG_ROLE_HEAL, ROLE_LABELS.healer end
    if role == "dps" then return LFG_ROLE_DPS, ROLE_LABELS.dps end
    return nil, ROLE_LABELS.any
end

local function formatCustomManualCandidate(UI, candidate, role)
    local requiredRoleId, requiredRoleLabel = getCustomRequiredRoleInfo(role)
    return UI:FormatManualAssignmentCandidate(candidate, requiredRoleId, requiredRoleLabel)
end

local function createCustomAssignmentPositionLabel(UI, trialKey, mechanic, slotIndex, assignment, y, palette, largeText, readOnly, parentOverride, poolKeyOverride)
    local mechanicId = mechanic.id
    local definition = mechanic.positions[slotIndex]
    local assignedName = assignment.name or MISSING
    local requiredRoleName = ROLE_LABELS[normalizeRequiredRole(definition.role)]
    local positionName = definition.name
    local unitTag = assignedName ~= MISSING and TP.GetUnitTagByName(assignedName) or nil
    local actualRole = assignedName ~= MISSING
        and TP.GetActualRoleKey(assignedName, assignment.assignedRole, unitTag) or nil
    if actualRole then assignment.assignedRole = actualRole end
    local actualRoleName = actualRole and TP.GetRoleLabel(actualRole) or nil
    local isOffline = unitTag and not IsUnitOnline(unitTag)
    local isDead = unitTag and TP.IsGroupMemberDead(unitTag) or false
    local assignmentBaseText = TP.FormatPositionAssignmentLabel(
        assignedName, positionName, actualRoleName, requiredRoleName)
    if isOffline then assignmentBaseText = assignmentBaseText .. " (offline)" end
    local isLocked = assignment.locked == true and assignedName ~= MISSING
    local display = TP.FormatAssignmentStatusText(assignmentBaseText, isDead, isLocked)

    local labelPoolKey = poolKeyOverride
        or (largeText and "customAssignmentPositionLabel" or "customOrganizerPositionLabel")
    local labelParent = parentOverride or UI.container
    local label = UI:AcquireListControl(labelParent, CT_LABEL, labelPoolKey)
    label.tpAssignmentPlayerName = assignedName ~= MISSING and assignedName or nil
    label.tpAssignmentUnitTag = assignedName ~= MISSING and unitTag or nil
    label.tpAssignmentBaseText = assignmentBaseText
    label.tpAssignmentIsLocked = isLocked
    label.tpAssignmentIsDead = isDead == true
    label.tpScrollAnchorKey = "custom-position:" .. tostring(trialKey)
        .. ":" .. tostring(mechanicId) .. ":" .. tostring(slotIndex)
    label.tpScrollAnchorY = y
    label.tpScrollAnchorHeight = largeText and 23 or 18
    -- In management dialogs, position previews align with the assignment
    -- title text (checkbox + row inset), rather than hanging to the left of it.
    local leftInset = parentOverride and 48 or 25
    label:SetAnchor(TOPLEFT, labelParent, TOPLEFT, leftInset, y)
    label:SetFont(customThemedFont("MEDIUM_FONT", largeText and 14 or 12))
    -- Use the same adaptive, tooltip-backed row treatment as built-in trials.
    local rowHeight = largeText and 23 or 18
    local desiredWidth = TP.ConfigureAssignmentRowLabel(label, display, 232, rowHeight)
    if parentOverride then
        label:SetDimensions(math.min(desiredWidth, 540), rowHeight)
    else
        UI:RegisterAdaptiveAssignmentLabel(label, desiredWidth, rowHeight)
    end
    local baseColor = TP.GetAssignmentLabelColor(palette, assignedName, isOffline)
    label:SetColor(unpack(baseColor))
    label:SetMouseEnabled(true)
    -- Organizer previews are read-only; MY ASSIGNMENTS retains the interactive handlers.
    if not readOnly then
        local dragContextKey = "custom:" .. tostring(trialKey) .. ":" .. tostring(mechanicId)
        label:SetHandler("OnMouseDown", function(control, mouseButton)
            if mouseButton == MOUSE_BUTTON_INDEX_LEFT and assignedName ~= MISSING then
                UI:BeginAssignmentDrag(control, dragContextKey, "custom",
                    nil, nil, trialKey, mechanicId, slotIndex,
                    assignedName, assignment.locked == true)
            end
        end)
        label:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if UI:FinishAssignmentDrag(control, mouseButton) then return end
        if not upInside then return end
        if assignedName == MISSING then
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT and mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT then return end
            local entries = {}
            for _, candidate in ipairs(TP.GetManualAssignmentCandidates()) do
                local candidateName = candidate.name
                local candidateLabel, tone = formatCustomManualCandidate(UI, candidate, definition.role)
                table.insert(entries, {
                    label = candidateLabel,
                    tone = tone,
                    callback = function()
                        TP.OverrideCustomAssignment(trialKey, mechanicId, slotIndex, candidateName, true)
                    end,
                })
            end
            UI:ShowPlayerAssignmentDropdown(control, "Assign " .. positionName .. " (" .. requiredRoleName .. ")", entries)
        elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
            local currentAssignments = ensureAssignmentTable(trialKey, mechanic)
            local positions = {}
            for targetIndex, targetDefinition in ipairs(mechanic.positions or {}) do
                local targetRoleId, targetRoleLabel = getCustomRequiredRoleInfo(targetDefinition.role)
                local targetAssignment = currentAssignments[targetIndex]
                positions[#positions + 1] = {
                    index = targetIndex,
                    name = targetDefinition.name,
                    requiredRoleId = targetRoleId,
                    requiredRoleLabel = targetRoleLabel,
                    locked = targetAssignment and targetAssignment.locked == true or false,
                    playerName = targetAssignment and targetAssignment.name or nil,
                }
            end
            local currentRoleIdForSlot, currentRoleLabelForSlot = getCustomRequiredRoleInfo(definition.role)

            UI:ShowAssignmentPlayerContextMenu({
                playerName = assignedName,
                positionName = positionName,
                positionIndex = slotIndex,
                anchorControl = control,
                currentLocked = assignment.locked == true,
                currentRequiredRoleId = currentRoleIdForSlot,
                currentRequiredRoleLabel = currentRoleLabelForSlot,
                positions = positions,
                onLockChanged = function(locked)
                    TP.SetCustomAssignmentLock(trialKey, mechanicId, slotIndex, locked)
                end,
                onRemove = function()
                    TP.ClearCustomAssignment(trialKey, mechanicId, slotIndex)
                end,
                onAssign = function(targetIndex)
                    TP.OverrideCustomAssignment(trialKey, mechanicId, targetIndex, assignedName, true)
                end,
                onReplace = function(candidateName)
                    TP.OverrideCustomAssignment(trialKey, mechanicId, slotIndex, candidateName, true)
                end,
            })
        elseif mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            local currentUnitTag = TP.GetUnitTagByName(assignedName)
            if currentUnitTag then
                TP.StartWhisperAssignment(assignedName, positionName)
            else
                TP.msg(string.format("Whisper not sent: %s is not currently in your group.", assignedName))
            end
        end
        end)
    else
        -- A pooled label may previously have represented an interactive row.
        -- Clear a recycled interactive handler so Organizer previews remain read-only.
        label:SetHandler("OnMouseUp", nil)
    end
    label:SetHandler("OnMouseEnter", function(control)
        local isDropTarget = not readOnly and UI:TrackAssignmentDragTarget(control,
            "custom:" .. tostring(trialKey) .. ":" .. tostring(mechanicId),
            slotIndex, assignment.locked == true, palette, baseColor)
        if not isDropTarget then control:SetColor(unpack(palette.hoverText)) end
    end)
    label:SetHandler("OnMouseExit", function(control)
        if not readOnly then UI:ClearAssignmentDragTarget(control, baseColor) end
        control:SetColor(unpack(baseColor))
    end)
    return label
end

local function appendCustomAssignmentsSection(UI, trialKey, startY, showEmpty)
    local mechanics = TP.GetCustomMechanics(trialKey)
    local visibleCount = #mechanics
    if visibleCount == 0 and not showEmpty then return startY, 0 end

    local palette = UI:GetPalette()
    local wm = WINDOW_MANAGER
    local y = startY

    local divider = UI:AcquireListControl(UI.container, CT_TEXTURE, "customListDivider")
    divider:SetDimensions(260, 1)
    divider.tpPanelWidthMode = "divider"
    divider:SetColor(unpack(palette.divider))
    divider:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    table.insert(UI.buttons, divider)
    y = y + 10

    local heading = UI:AcquireListControl(UI.container, CT_LABEL, "customListHeading")
    heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    heading:SetDimensions(200, 22)
    heading:SetFont(customThemedFont("MEDIUM_FONT", 14))
    heading:SetText("CUSTOM ASSIGNMENTS")
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + 26

    if visibleCount == 0 then
        local empty = UI:AcquireListControl(UI.container, CT_LABEL, "customListEmptyState")
        empty:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y)
        empty:SetDimensions(244, 22)
        empty:SetFont(customThemedFont("MEDIUM_FONT", 14))
        empty:SetText("No custom assignments for this trial.")
        empty:SetColor(unpack(palette.text))
        table.insert(UI.buttons, empty)
        y = y + 26
    end

    for _, mechanic in ipairs(mechanics) do
        local mechanicId = mechanic.id
        local row = createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette)
        table.insert(UI.buttons, row)
        y = y + 34

        if UI.customLastMechanicId == mechanicId then
            local assignments = ensureAssignmentTable(trialKey, mechanic)
            for slotIndex, assignment in ipairs(assignments) do
                local label = createCustomAssignmentPositionLabel(UI, trialKey, mechanic,
                    slotIndex, assignment, y, palette, true)
                table.insert(UI.buttons, label)
                y = y + 21
            end
            y = y + 6
        end
    end
    return y, y - startY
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
            -- Preserve no-match legacy trials in SavedVariables as a backup.
            table.insert(remaining, trial)
        end
    end
    TP.SV.customTrials = remaining
    TP.SV.legacyCustomTrialsMigrated = true
end

local function findTrialKeyForMechanic(mechanicId)
    if not mechanicId then return nil end
    for _, option in ipairs(getAssignmentTrialOptions()) do
        if findMechanic(option.key, mechanicId) then return option.key end
    end
    return nil
end

local function getExportableAssignments()
    local entries = {}
    for _, option in ipairs(getAssignmentTrialOptions()) do
        for index, mechanic in ipairs(TP.GetCustomMechanics(option.key)) do
            if mechanic and mechanic.id then
                table.insert(entries, {
                    trialKey = option.key,
                    trialName = option.label,
                    mechanic = mechanic,
                    selectionKey = option.key .. "\31" .. tostring(mechanic.id or index),
                })
            end
        end
    end
    return entries
end

local function appendExportAssignmentPreview(scrollChild, entry, entryKey, startY, palette, rowControls)
    local y = startY
    local mechanic = entry.mechanic
    local positions = type(mechanic.positions) == "table" and mechanic.positions or {}
    if #positions == 0 then
        local empty = createLabel(scrollChild, "No positions in this assignment.",
            48, y, 520, 18, "ZoFontGameSmall", palette.section, nil,
            TP.UI, "exportPreviewEmpty")
        empty.tpScrollAnchorKey = entryKey .. ":preview-empty"
        empty.tpScrollAnchorY = y
        empty.tpScrollAnchorHeight = 18
        table.insert(rowControls, empty)
        return y + 22
    end

    for slotIndex, _ in ipairs(positions) do
        -- Export previews show the state a recipient will actually get after
        -- importing the reusable template: every position starts unassigned.
        -- Reuse the same read-only assignment label as Organize and Bin so the
        -- @Missing marker, role wording, color and hover tooltip stay consistent.
        local previewAssignment = { name = MISSING }
        local label = createCustomAssignmentPositionLabel(
            TP.UI, entry.trialKey, mechanic, slotIndex, previewAssignment,
            y, palette, false, true, scrollChild, "exportPreviewPositionLabel")
        label.tpScrollAnchorKey = entryKey .. ":position:" .. tostring(slotIndex)
        label.tpScrollAnchorY = y
        label.tpScrollAnchorHeight = 18
        table.insert(rowControls, label)
        y = y + 19
    end
    return y + 3
end

local function appendBinAssignmentPreview(scrollChild, entry, entryKey, startY, palette, rowControls)
    local y = startY
    local safeEntry = type(entry) == "table" and entry or {}
    local mechanic = type(safeEntry.mechanic) == "table" and copyTable(safeEntry.mechanic) or nil
    if mechanic then
        if type(mechanic.positions) ~= "table" then mechanic.positions = {} end
        for index, position in ipairs(mechanic.positions) do
            if type(position) ~= "table" then
                local positionName = type(position) == "string" and position or ("Position " .. tostring(index))
                mechanic.positions[index] = {name = positionName, role = "any"}
            else
                position.name = type(position.name) == "string" and position.name or ("Position " .. tostring(index))
                position.role = normalizeRequiredRole(position.role)
            end
        end
    end
    local positions = mechanic and mechanic.positions or {}
    local savedAssignments = type(safeEntry.assignments) == "table" and safeEntry.assignments or {}
    if not mechanic or #positions == 0 then
        local empty = createLabel(scrollChild, "No saved position details are available.",
            48, y, 520, 18, "ZoFontGameSmall", palette.section, nil,
            TP.UI, "binPreviewEmpty")
        empty.tpScrollAnchorKey = entryKey .. ":preview-empty"
        empty.tpScrollAnchorY = y
        empty.tpScrollAnchorHeight = 18
        table.insert(rowControls, empty)
        return y + 22
    end

    for slotIndex, _ in ipairs(positions) do
        local saved = savedAssignments[slotIndex]
        -- The preview is read-only. Work on a copy so tooltip/role formatting
        -- cannot mutate the actual snapshot that will be restored or deleted.
        local previewAssignment = type(saved) == "table" and copyTable(saved) or {name = MISSING}
        local label = createCustomAssignmentPositionLabel(
            TP.UI, safeEntry.trialKey, mechanic, slotIndex, previewAssignment,
            y, palette, false, true, scrollChild, "customBinPreviewPositionLabel")
        label.tpScrollAnchorKey = entryKey .. ":position:" .. tostring(slotIndex)
        label.tpScrollAnchorY = y
        label.tpScrollAnchorHeight = 18
        table.insert(rowControls, label)
        y = y + 19
    end
    return y + 3
end

local function showExportTrialMenu(anchor)
    local existingPicker = TP.CustomExportPicker
    if existingPicker and not existingPicker:IsHidden() and existingPicker.sourceAnchor == anchor then
        existingPicker:SetHidden(true)
        return
    end

    local entries = getExportableAssignments()
    if #entries == 0 then
        TP.msg("There are no custom assignments to export yet.")
        return
    end

    local picker = TP.CustomExportPicker
    if not picker then
        picker = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomExportPicker")
        applyWindowPalette(picker, "EXPORT CUSTOM ASSIGNMENTS", 640, 490)
        TP.CustomExportPicker = picker
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(picker) end
    end
    picker:SetDimensions(640, 490)
    picker.sourceAnchor = anchor
    picker:SetClampedToScreen(true)
    picker:ClearAnchors()
    picker:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    refreshWindowPalette(picker, "EXPORT CUSTOM ASSIGNMENTS", 640, 490)
    applySavedWindowOpacity(picker)
    picker:SetHidden(false)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        picker, "TrialPositionsCustomExportScrollViewport", 18, 96, 604, 326)
    if not scrollOk then
        picker:SetHidden(true)
        TP.msg("The Export list could not be opened: " .. tostring(scrollError))
        return
    end

    for _, control in ipairs(picker.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    for _, control in ipairs(picker.rowControls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    picker.controls = {}
    picker.rowControls = {}
    picker.entries = entries
    -- Every export session starts empty; old selections never leak into a later export.
    picker.selected = {}
    picker.expandedEntryKey = nil
    picker.checkboxControls = {}
    TP.UI:BeginListControlReuse()

    local palette = TP.UI:GetPalette()
    local instruction = createLabel(picker,
        "Use the left checkboxes to select assignments. Click a row to preview its exported positions and roles.",
        18, 44, 604, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "exportPickerInstruction")
    table.insert(picker.controls, instruction)

    local selectionLabel = createLabel(picker, "", 18, 70, 350, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "exportPickerSelectionLabel")
    picker.selectionLabel = selectionLabel
    table.insert(picker.controls, selectionLabel)

    local function countSelected()
        local total = 0
        for _, entry in ipairs(picker.entries) do
            if picker.selected[entry.selectionKey] then total = total + 1 end
        end
        return total
    end

    local function updateSelectionUI(changedEntryKey)
        if changedEntryKey then
            local checkButton = picker.checkboxControls and picker.checkboxControls[changedEntryKey]
            if checkButton and checkButton.label then
                checkButton.label:SetText(picker.selected[changedEntryKey] and "[x]" or "[ ]")
            end
        else
            for entryKey, checkButton in pairs(picker.checkboxControls or {}) do
                if checkButton and checkButton.label then
                    checkButton.label:SetText(picker.selected[entryKey] and "[x]" or "[ ]")
                end
            end
        end
        selectionLabel:SetText(tostring(countSelected()) .. " selected  ·  "
            .. tostring(#picker.entries) .. " available")
        if picker.exportSelectedButton then
            picker.exportSelectedButton:SetEnabled(countSelected() > 0)
        end
        if picker.clearButton then picker.clearButton:SetEnabled(countSelected() > 0) end
    end

    local function captureScrollState()
        return TP.UI:CaptureSemanticScrollState(picker.scrollArea, picker.rowControls)
    end

    local function restoreScrollState(state)
        TP.UI:RestoreSemanticScrollState(
            picker.scrollViewport, picker.scrollArea, picker.rowControls, state)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(picker.scrollViewport, picker.scrollArea)
        end
    end

    local renderRows
    renderRows = function(scrollState)
        scrollState = scrollState or {offset = 0, anchors = {}}
        for _, control in ipairs(picker.rowControls or {}) do
            if control and control.SetHidden then control:SetHidden(true) end
        end
        picker.rowControls = {}
        picker.checkboxControls = {}
        TP.UI:BeginListControlReuse()

        local y = 0
        local trialCounts = {}
        for _, entry in ipairs(picker.entries) do
            trialCounts[entry.trialKey] = (trialCounts[entry.trialKey] or 0) + 1
        end
        local previousTrialKey
        for _, entry in ipairs(picker.entries) do
            local entryRef = entry
            local entryKey = entryRef.selectionKey
            local trialKey = entryRef.trialKey
            if trialKey ~= previousTrialKey then
                if previousTrialKey then y = y + 8 end
                previousTrialKey = trialKey
                local heading = createLabel(picker.scrollChild,
                    tostring(entryRef.trialName or "Unknown trial") .. "  ·  "
                        .. tostring(trialCounts[trialKey] or 0),
                    2, y, 600, 20, "ZoFontGameSmall", palette.section, nil,
                    TP.UI, "exportPickerTrialHeading")
                heading.tpScrollAnchorKey = "export-trial:" .. tostring(trialKey)
                heading.tpScrollAnchorY = y
                heading.tpScrollAnchorHeight = 20
                table.insert(picker.rowControls, heading)
                y = y + 24
            end

            local expanded = picker.expandedEntryKey == entryKey
            local selected = picker.selected[entryKey] == true

            local checkButton = createButton(picker.scrollChild, selected and "[x]" or "[ ]",
                0, y, 30, 28, function()
                    picker.selected[entryKey] = not picker.selected[entryKey]
                    updateSelectionUI(entryKey)
                end, TP.UI, "exportPickerSelectRow")
            picker.checkboxControls[entryKey] = checkButton
            checkButton.tpScrollAnchorKey = "export-check:" .. entryKey
            checkButton.tpScrollAnchorY = y
            checkButton.tpScrollAnchorHeight = 28
            table.insert(picker.rowControls, checkButton)

            local row
            row = createRow(picker.scrollChild,
                "•  " .. tostring(entryRef.mechanic.title or "Untitled"),
                y, palette, expanded, 568, function(control, mouseButton)
                    if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
                    local state = captureScrollState()
                    if expanded then
                        picker.expandedEntryKey = nil
                    else
                        picker.expandedEntryKey = entryKey
                    end
                    renderRows(state)
                end, TP.UI, "exportPickerRow", 36)
            row.tpScrollAnchorKey = "export-row:" .. entryKey
            row.tpScrollAnchorY = y
            row.tpScrollAnchorHeight = 28
            table.insert(picker.rowControls, row)
            y = y + 31

            if expanded then
                -- Export contains only the reusable template (position names and
                -- required roles), never the currently assigned player names.
                y = appendExportAssignmentPreview(
                    picker.scrollChild, entryRef, "export:" .. entryKey, y, palette, picker.rowControls)
            end
            y = y + 3
        end

        picker.contentHeight = math.max(326, y + 4)
        picker.scrollChild:SetDimensions(604, picker.contentHeight)
        ZO_Scroll_UpdateScrollBar(picker.scrollViewport, true)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(picker.scrollViewport, picker.scrollArea)
        end
        updateSelectionUI()
        restoreScrollState(scrollState)
    end

    local selectAll = createButton(picker, "Select all", 382, 68, 94, 28, function()
        for _, entry in ipairs(picker.entries) do picker.selected[entry.selectionKey] = true end
        updateSelectionUI()
    end, TP.UI, "exportPickerSelectAllButton")
    local clearSelection = createButton(picker, "Clear", 484, 68, 66, 28, function()
        picker.selected = {}
        updateSelectionUI()
    end, TP.UI, "exportPickerClearButton")
    picker.clearButton = clearSelection
    local exportSelected = createButton(picker, "Export selected", 430, 434, 110, 30, function()
        local selectedItems = {}
        for _, entry in ipairs(picker.entries) do
            if picker.selected[entry.selectionKey] then table.insert(selectedItems, entry) end
        end
        if #selectedItems == 0 then
            TP.msg("Select at least one custom assignment to export.")
            return
        end
        local code, exportError = serializeSelectedMechanics(selectedItems)
        if not code then
            TP.msg(exportError or "The selected assignments could not be exported.")
            return
        end
        picker:SetHidden(true)
        openTransferWindow("export", code, nil)
    end, TP.UI, "exportPickerExportButton")
    picker.exportSelectedButton = exportSelected
    local close = createButton(picker, "Close", 544, 434, 78, 30, function()
        picker:SetHidden(true)
    end, TP.UI, "exportPickerCloseButton")

    for _, control in ipairs({instruction, selectionLabel, selectAll, clearSelection,
        exportSelected, close}) do
        table.insert(picker.controls, control)
    end
    renderRows({offset = 0, anchors = {}})
    resetDialogScroll(picker.scrollViewport)
end

local function showCustomAssignmentBin()
    local existingBin = TP.CustomAssignmentBinWindow
    if existingBin and not existingBin:IsHidden() then
        existingBin:SetHidden(true)
        return
    end
    if not ensureTables() then return end

    local bin = TP.CustomAssignmentBinWindow
    if not bin then
        bin = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomAssignmentBin")
        applyWindowPalette(bin, "DELETED CUSTOM ASSIGNMENTS", 640, 490)
        TP.CustomAssignmentBinWindow = bin
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(bin) end
    end

    bin:SetDimensions(640, 490)
    bin:SetClampedToScreen(true)
    bin:ClearAnchors()
    bin:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    refreshWindowPalette(bin, "DELETED CUSTOM ASSIGNMENTS", 640, 490)
    applySavedWindowOpacity(bin)
    bin:SetHidden(false)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        bin, "TrialPositionsCustomBinScrollViewport", 18, 96, 604, 326)
    if not scrollOk then
        bin:SetHidden(true)
        TP.msg("The Bin could not be opened: " .. tostring(scrollError))
        return
    end

    for _, control in ipairs(bin.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    for _, control in ipairs(bin.rowControls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    bin.controls = {}
    bin.rowControls = {}
    bin.selected = {}
    bin.expandedEntry = nil
    bin.deleteSelectedArmed = false
    bin.checkboxControls = {}
    TP.UI:BeginListControlReuse()

    local palette = TP.UI:GetPalette()
    local instruction = createLabel(bin,
        "Use the left checkboxes to select entries. Click a row to preview its saved positions before restoring or deleting.",
        18, 44, 604, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "binInstructionLabel")
    table.insert(bin.controls, instruction)

    local status = createLabel(bin, "", 18, 70, 350, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "binStatusLabel")
    bin.statusLabel = status
    table.insert(bin.controls, status)

    local function getTrash()
        return TP.SV.customAssignmentTrash or {}
    end

    local function countSelected()
        local count = 0
        for _, entry in ipairs(getTrash()) do
            if bin.selected[entry] then count = count + 1 end
        end
        return count
    end

    local function disarmDelete()
        bin.deleteSelectedArmed = false
        if bin.deleteSelectedButton and bin.deleteSelectedButton.label then
            bin.deleteSelectedButton.label:SetText("Delete selected")
        end
    end

    local function updateSelectionUI(changedEntry)
        if changedEntry then
            local checkButton = bin.checkboxControls and bin.checkboxControls[changedEntry]
            if checkButton and checkButton.label then
                checkButton.label:SetText(bin.selected[changedEntry] and "[x]" or "[ ]")
            end
        else
            for entryRef, checkButton in pairs(bin.checkboxControls or {}) do
                if checkButton and checkButton.label then
                    checkButton.label:SetText(bin.selected[entryRef] and "[x]" or "[ ]")
                end
            end
        end
        local trash = getTrash()
        local count = countSelected()
        status:SetText(tostring(count) .. " selected  ·  " .. tostring(#trash) .. " in Bin")
        if bin.selectAllButton then bin.selectAllButton:SetEnabled(#trash > 0) end
        if bin.clearButton then bin.clearButton:SetEnabled(count > 0) end
        if bin.restoreSelectedButton then bin.restoreSelectedButton:SetEnabled(count > 0) end
        if bin.deleteSelectedButton then bin.deleteSelectedButton:SetEnabled(count > 0) end
        if not bin.deleteSelectedArmed and bin.deleteSelectedButton and bin.deleteSelectedButton.label then
            bin.deleteSelectedButton.label:SetText("Delete selected")
        end
    end

    local function captureScrollState()
        return TP.UI:CaptureSemanticScrollState(bin.scrollArea, bin.rowControls)
    end

    local function restoreScrollState(state)
        TP.UI:RestoreSemanticScrollState(
            bin.scrollViewport, bin.scrollArea, bin.rowControls, state)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(bin.scrollViewport, bin.scrollArea)
        end
    end

    local renderRows
    renderRows = function(scrollState)
        scrollState = scrollState or {offset = 0, anchors = {}}
        disarmDelete()
        for _, control in ipairs(bin.rowControls or {}) do
            if control and control.SetHidden then control:SetHidden(true) end
        end
        bin.rowControls = {}
        bin.checkboxControls = {}
        TP.UI:BeginListControlReuse()

        local trash = getTrash()
        local y = 0
        if #trash == 0 then
            local empty = createLabel(bin.scrollChild, "The Bin is empty.",
                12, 12, 580, 36, "ZoFontGame", palette.text, nil,
                TP.UI, "binEmptyState")
            empty.tpScrollAnchorKey = "bin-empty"
            empty.tpScrollAnchorY = 12
            empty.tpScrollAnchorHeight = 36
            table.insert(bin.rowControls, empty)
            y = 58
        else
            -- Group visually by the first occurrence of each trial in the
            -- newest-first Bin. Entries inside each group retain that order.
            local trialGroups, trialGroupOrder = {}, {}
            for trashIndex, entry in ipairs(trash) do
                local safeEntry = type(entry) == "table" and entry or {}
                local trialKey = type(safeEntry.trialKey) == "string" and safeEntry.trialKey or nil
                local groupKey = trialKey or "__unknown_trial__"
                local group = trialGroups[groupKey]
                if not group then
                    group = {
                        key = groupKey,
                        trialKey = trialKey,
                        label = trialKey and TP.GetCustomTrialName(trialKey) or nil,
                        entries = {},
                    }
                    group.label = group.label or "Unknown trial"
                    trialGroups[groupKey] = group
                    table.insert(trialGroupOrder, group)
                end
                table.insert(group.entries, {entry = entry, originalIndex = trashIndex})
            end

            for groupIndex, group in ipairs(trialGroupOrder) do
                if groupIndex > 1 then y = y + 8 end
                local heading = createLabel(bin.scrollChild,
                    tostring(group.label) .. "  ·  " .. tostring(#group.entries),
                    2, y, 600, 20, "ZoFontGameSmall", palette.section, nil,
                    TP.UI, "binTrialHeading")
                heading.tpScrollAnchorKey = "bin-trial:" .. tostring(group.key)
                heading.tpScrollAnchorY = y
                heading.tpScrollAnchorHeight = 20
                table.insert(bin.rowControls, heading)
                y = y + 24

                for _, groupedEntry in ipairs(group.entries) do
                    local trashIndex = groupedEntry.originalIndex
                    local entryRef = groupedEntry.entry
                    local safeEntry = type(entryRef) == "table" and entryRef or {}
                    local mechanic = type(safeEntry.mechanic) == "table" and safeEntry.mechanic or nil
                    -- Table identity remains stable while earlier Bin rows are
                    -- restored/deleted, so semantic scroll anchors do not drift.
                    local entryKey = type(entryRef) == "table"
                        and ("bin-entry:" .. tostring(entryRef))
                        or ("bin-entry:damaged:" .. tostring(trashIndex) .. ":" .. tostring(entryRef))
                    local title = type(mechanic) == "table" and mechanic.title or "Damaged assignment"
                    local expanded = bin.expandedEntry == entryRef
                    local selected = bin.selected[entryRef] == true

                    local checkButton = createButton(bin.scrollChild, selected and "[x]" or "[ ]",
                        0, y, 30, 28, function()
                            disarmDelete()
                            bin.selected[entryRef] = not bin.selected[entryRef]
                            updateSelectionUI(entryRef)
                        end, TP.UI, "binSelectRow")
                    bin.checkboxControls[entryRef] = checkButton
                    checkButton.tpScrollAnchorKey = entryKey .. ":check"
                    checkButton.tpScrollAnchorY = y
                    checkButton.tpScrollAnchorHeight = 28
                    table.insert(bin.rowControls, checkButton)

                    local row = createRow(bin.scrollChild,
                        "•  " .. tostring(title),
                        y, palette, expanded, 568, function(control, mouseButton)
                            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT then return end
                            local state = captureScrollState()
                            if expanded then
                                bin.expandedEntry = nil
                            else
                                bin.expandedEntry = entryRef
                            end
                            renderRows(state)
                        end, TP.UI, "binAssignmentRow", 36)
                    row.tpScrollAnchorKey = entryKey .. ":row"
                    row.tpScrollAnchorY = y
                    row.tpScrollAnchorHeight = 28
                    table.insert(bin.rowControls, row)
                    y = y + 31

                    if expanded then
                        y = appendBinAssignmentPreview(
                            bin.scrollChild, entryRef, entryKey, y, palette, bin.rowControls)
                    end
                    y = y + 3
                end
            end
        end

        bin.contentHeight = math.max(326, y + 4)
        bin.scrollChild:SetDimensions(604, bin.contentHeight)
        ZO_Scroll_UpdateScrollBar(bin.scrollViewport, true)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(bin.scrollViewport, bin.scrollArea)
        end
        updateSelectionUI()
        restoreScrollState(scrollState)
    end

    local selectAll = createButton(bin, "Select all", 382, 68, 94, 28, function()
        disarmDelete()
        bin.selected = {}
        for _, entry in ipairs(getTrash()) do bin.selected[entry] = true end
        updateSelectionUI()
    end, TP.UI, "binSelectAllButton")
    bin.selectAllButton = selectAll
    local clearSelection = createButton(bin, "Clear", 484, 68, 66, 28, function()
        disarmDelete()
        bin.selected = {}
        updateSelectionUI()
    end, TP.UI, "binClearButton")
    bin.clearButton = clearSelection

    local restoreSelected = createButton(bin, "Restore selected", 280, 434, 126, 30, function()
        local selectedCount = countSelected()
        if selectedCount == 0 then
            TP.msg("Select at least one Bin entry to restore.")
            return
        end
        local state = captureScrollState()
        local restored, failed = 0, 0
        -- Process newest to oldest, matching Restore All's established ordering.
        -- Successful entries are removed at the current index, so the next row
        -- naturally shifts into the same index.
        local index = 1
        while index <= #getTrash() do
            local entryRef = getTrash()[index]
            if bin.selected[entryRef] then
                local ok, result = TP.RestoreCustomAssignmentFromTrash(index)
                if ok then
                    restored = restored + 1
                else
                    failed = failed + 1
                    index = index + 1
                end
            else
                index = index + 1
            end
        end
        bin.selected = {}
        bin.expandedEntry = nil
        disarmDelete()
        if restored > 0 and TP.UI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        TP.msg(tostring(restored) .. " assignment(s) restored."
            .. (failed > 0 and (" " .. tostring(failed) .. " could not be restored and remain in the Bin.") or ""))
        renderRows(state)
    end, TP.UI, "binRestoreSelectedButton")
    bin.restoreSelectedButton = restoreSelected

    local deleteSelected
    deleteSelected = createButton(bin, "Delete selected", 414, 434, 118, 30, function()
        local selectedCount = countSelected()
        if selectedCount == 0 then
            TP.msg("Select at least one Bin entry to delete.")
            return
        end
        if not bin.deleteSelectedArmed then
            bin.deleteSelectedArmed = true
            deleteSelected.label:SetText("Confirm (" .. tostring(selectedCount) .. ")")
            return
        end
        local state = captureScrollState()
        local deleted = 0
        -- Delete from the bottom upward so remaining array indices stay valid.
        local trash = getTrash()
        for index = #trash, 1, -1 do
            local entryRef = trash[index]
            if bin.selected[entryRef] and TP.DeleteCustomAssignmentTrashEntry(index) then
                deleted = deleted + 1
            end
        end
        bin.selected = {}
        bin.expandedEntry = nil
        disarmDelete()
        TP.msg(tostring(deleted) .. " assignment(s) permanently deleted from the Bin.")
        renderRows(state)
    end, TP.UI, "binDeleteSelectedButton")
    bin.deleteSelectedButton = deleteSelected

    local close = createButton(bin, "Close", 544, 434, 78, 30, function()
        bin:SetHidden(true)
        disarmDelete()
    end, TP.UI, "binCloseButton")

    for _, control in ipairs({instruction, status, selectAll, clearSelection,
        restoreSelected, deleteSelected, close}) do
        table.insert(bin.controls, control)
    end

    bin:SetHandler("OnHide", function()
        disarmDelete()
    end)
    renderRows({offset = 0, anchors = {}})
    resetDialogScroll(bin.scrollViewport)
end

local function showCustomAssignmentManager()
    local existingManager = TP.CustomAssignmentManagerWindow
    if existingManager and not existingManager:IsHidden() then
        existingManager:SetHidden(true)
        return
    end
    if not ensureTables() then return end

    local entries = getExportableAssignments()
    local manager = TP.CustomAssignmentManagerWindow
    if not manager then
        manager = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomAssignmentManager")
        applyWindowPalette(manager, "ORGANIZE CUSTOM ASSIGNMENTS", 640, 620)
        TP.CustomAssignmentManagerWindow = manager
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(manager) end
    end

    manager:SetDimensions(640, 620)
    refreshWindowPalette(manager, "ORGANIZE CUSTOM ASSIGNMENTS", 640, 620)
    applySavedWindowOpacity(manager)
    manager:SetClampedToScreen(true)
    manager:ClearAnchors()
    manager:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        manager, "TrialPositionsCustomManagerScrollViewport", 18, 104, 604, 450)
    if not scrollOk then
        TP.msg("The Organize list could not be initialized: " .. tostring(scrollError))
        return
    end

    local palette = TP.UI:GetPalette()
    manager.controls = manager.controls or {}
    manager.rowControls = manager.rowControls or {}
    for _, control in ipairs(manager.rowControls) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    manager.rowControls = {}
    TP.UI:BeginListControlReuse()

    if not manager.instruction then
        manager.instruction = createLabel(manager,
            "Reorder within each trial using ↑ / ↓. Checkboxes are only for multi-delete.",
            18, 44, 604, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "customOrganizerInstruction")
        manager.selectionLabel = createLabel(manager, "", 18, 74, 340, 20,
            "ZoFontGameSmall", palette.section, nil, TP.UI, "customOrganizerSelectionLabel")
        manager.selectAllButton = createButton(manager, "Select all", 382, 68, 94, 28, function() end,
            TP.UI, "customOrganizerSelectAllButton")
        manager.clearButton = createButton(manager, "Clear", 484, 68, 66, 28, function() end,
            TP.UI, "customOrganizerClearButton")
        manager.deleteButton = createButton(manager, "Move selected to Bin", 360, 570, 168, 32, function() end,
            TP.UI, "customOrganizerDeleteButton")
        manager.closeButton = createButton(manager, "Close", 536, 570, 86, 32, function() end,
            TP.UI, "customOrganizerCloseButton")
        manager.controls = {manager.instruction, manager.selectionLabel, manager.selectAllButton,
            manager.clearButton, manager.deleteButton, manager.closeButton}
    else
        -- Reapply the active palette after a theme change while keeping one set
        -- of static window controls alive for the lifetime of the dialog.
        manager.instruction:SetColor(unpack(palette.text))
        manager.selectionLabel:SetColor(unpack(palette.section))
    end
    for _, button in ipairs({manager.selectAllButton, manager.clearButton,
        manager.deleteButton, manager.closeButton}) do
        refreshButtonBasePalette(button, palette)
    end

    manager.entries = entries
    manager.selected = {}
    manager.deleteArmed = false
    manager.expandedEntryKey = nil

    local function countSelected()
        local count = 0
        for _, entry in ipairs(manager.entries) do
            if manager.selected[entry.selectionKey] then count = count + 1 end
        end
        return count
    end

    local function disarmDelete()
        manager.deleteArmed = false
        if manager.deleteButton and manager.deleteButton.label then
            manager.deleteButton.label:SetText("Move selected to Bin")
        end
    end

    -- Selection changes do not affect row layout. Update the existing check
    -- buttons and summary in place instead of rebuilding the entire list.
    local function updateSelectionUI(changedEntryKey)
        local count = countSelected()
        if changedEntryKey then
            local checkButton = manager.checkboxControls and manager.checkboxControls[changedEntryKey]
            if checkButton and checkButton.label then
                checkButton.label:SetText(manager.selected[changedEntryKey] and "[x]" or "[ ]")
            end
        else
            for entryKey, checkButton in pairs(manager.checkboxControls or {}) do
                if checkButton and checkButton.label then
                    checkButton.label:SetText(manager.selected[entryKey] and "[x]" or "[ ]")
                end
            end
        end
        manager.selectionLabel:SetText(tostring(count) .. " selected for deletion  ·  "
            .. tostring(#manager.entries) .. " total")
        manager.selectAllButton:SetEnabled(#manager.entries > 0)
        manager.clearButton:SetEnabled(count > 0)
        manager.deleteButton:SetEnabled(count > 0)
        if not manager.deleteArmed then
            manager.deleteButton.label:SetText("Move selected to Bin")
        end
    end

    local function captureScrollState()
        return TP.UI:CaptureSemanticScrollState(manager.scrollArea, manager.rowControls)
    end

    local function restoreScrollState(state)
        TP.UI:RestoreSemanticScrollState(
            manager.scrollViewport, manager.scrollArea, manager.rowControls, state)
    end

    local renderList
    local function refreshEntries(scrollState)
        manager.entries = getExportableAssignments()
        if not scrollState then scrollState = {offset = 0, anchors = {}} end
        renderList(scrollState)
    end

    local function moveEntry(entry, direction)
        disarmDelete()
        -- The lookup and swap operate on this entry's own trial array only.
        -- No global list is ever reordered, so a row cannot cross trial groups.
        local mechanics = TP.GetCustomMechanics(entry.trialKey)
        local index
        for i, mechanic in ipairs(mechanics) do
            if mechanic and mechanic.id == entry.mechanic.id then
                index = i
                break
            end
        end
        if not index then return end
        local targetIndex = index + (direction == "up" and -1 or 1)
        if targetIndex < 1 or targetIndex > #mechanics then return end
        local scrollState = captureScrollState()
        mechanics[index], mechanics[targetIndex] = mechanics[targetIndex], mechanics[index]
        manager.entries = getExportableAssignments()
        renderList(scrollState)
        if TP.UI and TP.UI.activeTab == "builtIn" and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
    end

    local function deleteSelected()
        local selectedCount = countSelected()
        if selectedCount == 0 then
            disarmDelete()
            TP.msg("Select at least one custom assignment to move to the Bin.")
            return
        end
        if not manager.deleteArmed then
            manager.deleteArmed = true
            manager.deleteButton.label:SetText("Confirm move to Bin (" .. tostring(selectedCount) .. ")")
            return
        end
        local scrollState = captureScrollState()
        local selectedEntries = {}
        for _, entry in ipairs(manager.entries) do
            if manager.selected[entry.selectionKey] then
                table.insert(selectedEntries, entry)
            end
        end
        local moved, failed = 0, 0
        -- Delete in reverse display order because each removal is inserted at
        -- the front of the newest-first Bin. Its visible order stays predictable.
        for index = #selectedEntries, 1, -1 do
            local entry = selectedEntries[index]
            local ok = TP.DeleteCustomAssignmentToTrash(entry.trialKey, entry.mechanic.id)
            if ok then moved = moved + 1 else failed = failed + 1 end
        end
        manager.selected = {}
        manager.expandedEntryKey = nil
        disarmDelete()
        refreshEntries(scrollState)
        if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
        TP.msg(tostring(moved) .. " custom assignment(s) moved to the Bin. The Bin keeps only the 20 most recent; older entries are discarded."
            .. (failed > 0 and (" " .. tostring(failed) .. " could not be moved.") or ""))
    end

    renderList = function(scrollState)
        scrollState = scrollState or captureScrollState()
        for _, control in ipairs(manager.rowControls or {}) do
            if control and control.SetHidden then control:SetHidden(true) end
        end
        manager.rowControls = {}
        manager.checkboxControls = {}
        TP.UI:BeginListControlReuse()

        local y = 0
        local any = false
        local contentWidth = 604
        for _, option in ipairs(getAssignmentTrialOptions()) do
            local trialKey = option.key
            local trialLabel = option.label
            local mechanics = TP.GetCustomMechanics(trialKey)
            if #mechanics > 0 then
                any = true
                local heading = createLabel(manager.scrollChild,
                    tostring(trialLabel) .. "  ·  " .. tostring(#mechanics),
                    2, y, contentWidth - 4, 20, "ZoFontGameSmall", palette.section, nil,
                    TP.UI, "customOrganizerTrialHeading")
                heading.tpScrollAnchorKey = "organize-trial:" .. tostring(trialKey)
                heading.tpScrollAnchorY = y
                heading.tpScrollAnchorHeight = 20
                table.insert(manager.rowControls, heading)
                y = y + 24

                for index, mechanic in ipairs(mechanics) do
                    -- Copy loop values into per-row locals for Lua 5.1 event closures.
                    local mechanicRef = mechanic
                    local mechanicId = tostring(mechanicRef.id)
                    local rowIndex = index
                    local rowTrialKey = trialKey
                    local entryKey = rowTrialKey .. "\31" .. mechanicId
                    local selected = manager.selected[entryKey] == true
                    local expanded = manager.expandedEntryKey == entryKey
                    local checkButton = createButton(manager.scrollChild, selected and "[x]" or "[ ]",
                        0, y, 30, 28, function()
                            disarmDelete()
                            manager.selected[entryKey] = not manager.selected[entryKey]
                            updateSelectionUI(entryKey)
                        end, TP.UI, "customOrganizerSelectRow")
                    manager.checkboxControls[entryKey] = checkButton
                    checkButton.tpScrollAnchorKey = "organize-check:" .. entryKey
                    checkButton.tpScrollAnchorY = y
                    checkButton.tpScrollAnchorHeight = 28
                    table.insert(manager.rowControls, checkButton)

                    local row = createRow(manager.scrollChild, "•  " .. tostring(mechanic.title or "Untitled"),
                        y, palette, expanded, 446, function(control, mouseButton)
                            if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                                local state = captureScrollState()
                                if expanded then
                                    manager.expandedEntryKey = nil
                                else
                                    manager.expandedEntryKey = entryKey
                                end
                                renderList(state)
                            elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
                                TP.UI:ShowThemedMenu(control, {
                                    {label = "Edit custom assignment", callback = function()
                                        openMechanicEditor(rowTrialKey, findMechanic(rowTrialKey, mechanicId))
                                    end},
                                    {label = "Export this assignment", callback = function()
                                        local code, exportError = serializeMechanics(rowTrialKey, mechanicId)
                                        if code then
                                            openTransferWindow("export", code, rowTrialKey)
                                        else
                                            TP.msg(exportError or "This assignment could not be exported.")
                                        end
                                    end},
                                    {separator = true},
                                    {label = "Delete custom assignment", tone = "danger", callback = function()
                                        local state = captureScrollState()
                                        local ok, err = TP.DeleteCustomAssignmentToTrash(rowTrialKey, mechanicId)
                                        if not ok then TP.msg(err or "The assignment could not be moved to the Bin.") return end
                                        manager.selected[entryKey] = nil
                                        if manager.expandedEntryKey == entryKey then manager.expandedEntryKey = nil end
                                        refreshEntries(state)
                                        if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
                                    end},
                                }, {parentWindow = manager})
                            end
                        end, TP.UI, "customOrganizerAssignmentRow", 36)
                    row.tpScrollAnchorKey = "organize-row:" .. entryKey
                    row.tpScrollAnchorY = y
                    row.tpScrollAnchorHeight = 28
                    table.insert(manager.rowControls, row)

                    local upButton = createButton(manager.scrollChild, "↑", 488, y, 36, 28,
                        function() moveEntry({trialKey = rowTrialKey, mechanic = mechanicRef}, "up") end,
                        TP.UI, "customOrganizerMoveUp")
                    upButton:SetEnabled(rowIndex > 1)
                    upButton:SetAlpha(rowIndex > 1 and 1 or 0.35)
                    upButton.tpScrollAnchorKey = "organize-up:" .. entryKey
                    upButton.tpScrollAnchorY = y
                    upButton.tpScrollAnchorHeight = 28
                    table.insert(manager.rowControls, upButton)

                    local downButton = createButton(manager.scrollChild, "↓", 530, y, 36, 28,
                        function() moveEntry({trialKey = rowTrialKey, mechanic = mechanicRef}, "down") end,
                        TP.UI, "customOrganizerMoveDown")
                    downButton:SetEnabled(rowIndex < #mechanics)
                    downButton:SetAlpha(rowIndex < #mechanics and 1 or 0.35)
                    downButton.tpScrollAnchorKey = "organize-down:" .. entryKey
                    downButton.tpScrollAnchorY = y
                    downButton.tpScrollAnchorHeight = 28
                    table.insert(manager.rowControls, downButton)
                    y = y + 31

                    if expanded then
                        local assignments = ensureAssignmentTable(rowTrialKey, mechanicRef)
                        for slotIndex, assignment in ipairs(assignments) do
                            local label = createCustomAssignmentPositionLabel(
                                TP.UI, rowTrialKey, mechanicRef, slotIndex, assignment,
                                y, palette, false, true, manager.scrollChild)
                            table.insert(manager.rowControls, label)
                            y = y + 18
                        end
                        y = y + 4
                    end
                end
                y = y + 8
            end
        end

        if not any then
            local empty = createLabel(manager.scrollChild,
                "No custom assignments yet. Create one or import an assignment first.",
                12, 12, contentWidth - 24, 34, "ZoFontGameSmall", palette.text, nil,
                TP.UI, "customOrganizerEmptyState")
            empty.tpScrollAnchorKey = "organize-empty"
            empty.tpScrollAnchorY = 12
            empty.tpScrollAnchorHeight = 34
            table.insert(manager.rowControls, empty)
            y = 58
        end

        manager.contentHeight = math.max(450, y + 8)
        manager.scrollChild:SetDimensions(contentWidth, manager.contentHeight)
        ZO_Scroll_UpdateScrollBar(manager.scrollViewport, true)
        if TP.UI and TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(manager.scrollViewport, manager.scrollArea)
        end
        updateSelectionUI()
        restoreScrollState(scrollState)
    end

    manager.selectAllButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        disarmDelete()
        manager.selected = {}
        for _, entry in ipairs(manager.entries) do manager.selected[entry.selectionKey] = true end
        updateSelectionUI()
    end)
    manager.clearButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
        disarmDelete()
        manager.selected = {}
        updateSelectionUI()
    end)
    manager.deleteButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then deleteSelected() end
    end)
    manager.refresh = function()
        refreshEntries(captureScrollState())
    end
    manager.closeButton:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then manager:SetHidden(true) end
    end)
    manager:SetHandler("OnHide", function()
        disarmDelete()
        if TP.UI and TP.UI.HideThemedMenuForParent then
            TP.UI:HideThemedMenuForParent(manager)
        end
    end)

    manager:SetHidden(false)
    renderList({offset = 0, anchors = {}})
end

local function populateCustomMechanicList(UI)
    if not UI.window or not UI.container then UI:Create() end
    if not ensureTables() then return end
    UI:HideTrialDropdown()
    UI:ClearButtons()
    UI:BeginListControlReuse()
    UI:BeginAdaptiveWidthLayout()
    UI:UpdateCustomTabAppearance()

    local palette = UI:GetPalette()
    local y = 0

    local divider = UI:AcquireListControl(UI.container, CT_TEXTURE, "customCreateTopDivider")
    divider:SetDimensions(260, 1)
    divider.tpPanelWidthMode = "divider"
    divider:SetColor(unpack(palette.divider))
    divider:SetAnchor(TOP, UI.container, TOP, 0, y)
    divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    table.insert(UI.buttons, divider)
    y = y + 10

    local heading = UI:AcquireListControl(UI.container, CT_LABEL, "customCreateHeading")
    heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    heading:SetDimensions(150, 20)
    heading:SetFont(customPlainFont("ZoFontGame"))
    heading:SetText("CREATE NEW")
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + 24

    local createAssignmentButton = createButton(UI.container, "+ Create Custom", 0, y, 169, 26, function()
        openMechanicEditor(nil, nil)
    end, UI, "customCreateAssignmentButton")
    createAssignmentButton.tpPanelWidthMode = "customCreatePrimary"
    createAssignmentButton.tpPanelRowY = y
    table.insert(UI.buttons, createAssignmentButton)

    local organizeButton = createButton(UI.container, "Organize", 175, y, 85, 26, function()
        showCustomAssignmentManager()
    end, UI, "customCreateOrganizeButton")
    organizeButton.tpPanelWidthMode = "customCreateSecondary"
    organizeButton.tpPanelRowY = y
    table.insert(UI.buttons, organizeButton)
    y = y + 34

    local importButton = createButton(UI.container, "Import", 0, y, 84, 26, function()
        openTransferWindow("import", "", nil, true)
    end, UI, "customCreateImportButton")
    importButton.tpPanelWidthMode = "customCreateAction"
    importButton.tpPanelActionIndex = 0
    importButton.tpPanelRowY = y
    local exportButton
    exportButton = createButton(UI.container, "Export", 88, y, 84, 26, function()
        showExportTrialMenu(exportButton)
    end, UI, "customCreateExportButton")
    exportButton.tpPanelWidthMode = "customCreateAction"
    exportButton.tpPanelActionIndex = 1
    exportButton.tpPanelRowY = y
    local binButton = createButton(UI.container, "Bin", 176, y, 84, 26, function()
        showCustomAssignmentBin()
    end, UI, "customCreateBinButton")
    binButton.tpPanelWidthMode = "customCreateAction"
    binButton.tpPanelActionIndex = 2
    binButton.tpPanelRowY = y
    table.insert(UI.buttons, importButton)
    table.insert(UI.buttons, exportButton)
    table.insert(UI.buttons, binButton)
    y = y + 34

    UI.contentHeight = y + 8
    UI.container:SetDimensions(260, UI.contentHeight)
    UI.window:SetDimensions(280, y + 84)
    UI:ApplyAdaptivePanelWidth()
    UI.lastRenderedListView = "customCreate"
end

local function installUI()
    local UI = TP.UI
    if not UI or UI.customWrapperInstalled then return end

    local originalPopulate = UI.PopulateMechanicList
    UI.PopulateMechanicList = function(self, ...)
        if self.activeTab == "custom" then
            local result = populateCustomMechanicList(self)
            if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
            return result
        end

        local selectedZoneId = self:GetSelectedZoneId()
        local scrollOffset = self:BeginMyAssignmentsRefresh(selectedZoneId)
        local selectedKey = selectedZoneId and TP.GetCustomTrialKeyForZone(selectedZoneId) or self.myAssignmentsTrialKey
        if not selectedKey or not TP.GetCustomTrialName(selectedKey) then
            selectedKey = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
        end
        self.myAssignmentsTrialKey = selectedKey
        if TP.SV then TP.SV.myAssignmentsTrialKey = selectedKey end

        local result = originalPopulate(self, ...)
        addAssignmentTabs(self)
        self:UpdateCustomTabAppearance()
        self.window:SetDimensions(280, self.window:GetHeight() + 26)

        if selectedKey then
            local startY = self.container:GetHeight() - 40
            local finalY = appendCustomAssignmentsSection(self, selectedKey, startY, false)
            local extraHeight = math.max(0, finalY - startY + 10)
            if extraHeight > 0 then
                self.container:SetDimensions(260, self.container:GetHeight() + extraHeight)
                self.window:SetDimensions(280, self.window:GetHeight() + extraHeight)
            end
            -- The custom section is appended after the built-in builder has
            -- measured its rows; keep the shared height metric in sync so the
            -- responsive viewport does not clip the appended custom entries.
            self.contentHeight = self.container:GetHeight()
        end
        self:ApplyAdaptivePanelWidth()
        self:EndMyAssignmentsRefresh(scrollOffset)
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return result
    end

    local originalSetSelectedTrial = UI.SetSelectedTrial
    UI.SetSelectedTrial = function(self, zoneId, isManual)
        self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(zoneId)
        if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        self.customLastMechanicId = nil
        return originalSetSelectedTrial(self, zoneId, isManual)
    end

    local originalShouldExpandMechanic = UI.ShouldExpandMechanic
    UI.ShouldExpandMechanic = function(self, mechanicName, savedZone)
        if self.activeTab == "builtIn" and self.customLastMechanicId then return false end
        return originalShouldExpandMechanic(self, mechanicName, savedZone)
    end

    if TP.AssignSpecificMechanic and not TP.customAssignSpecificWrapper then
        local originalAssignSpecificMechanic = TP.AssignSpecificMechanic
        TP.AssignSpecificMechanic = function(zoneId, mechanicName, ...)
            if TP.UI then TP.UI.customLastMechanicId = nil end
            return originalAssignSpecificMechanic(zoneId, mechanicName, ...)
        end
        TP.customAssignSpecificWrapper = true
    end

    function UI:CloseCustomAssignmentChildWindows()
        self:HideThemedMenu()
        self:HidePlayerAssignmentDropdown()
        self:HideTrialDropdown()

        local childWindows = {
            TP.CustomMechanicEditor,
            TP.CustomTransferWindow,
            TP.CustomExportPicker,
            TP.CustomAssignmentBinWindow,
            TP.CustomAssignmentManagerWindow,
        }
        for _, child in ipairs(childWindows) do
            if child and not child:IsHidden() then
                child:SetHidden(true)
            end
        end
    end

    UI.customWrapperInstalled = true
    addAssignmentTabs(UI)
    installTabOpacity(UI)
end

function TP.InitializeCustomAssignments()
    if not ensureTables() then return end
    if not TP.UI then return end
    migrateLegacyCustomTrials()
    -- Retire the obsolete custom-trial selector field from older SavedVariables.
    TP.SV.customSelectedTrialKey = nil
    local selectedZoneId = TP.UI:GetSelectedZoneId()
    local savedMainTrialKey = TP.SV.myAssignmentsTrialKey
    if selectedZoneId and TP.GetTrialData(selectedZoneId) then
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(selectedZoneId)
    elseif savedMainTrialKey and TP.GetCustomTrialName(savedMainTrialKey)
        and select(1, splitTrialKey(savedMainTrialKey)) == "zone" then
        TP.UI.myAssignmentsTrialKey = savedMainTrialKey
    else
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
    end
    TP.SV.myAssignmentsTrialKey = TP.UI.myAssignmentsTrialKey
    installUI()
    -- Rebuild the built-in list once after moving its container below the new
    -- tab row, so the initial window height accounts for the added 26 pixels.
    if TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end

    -- Group events are coordinated centrally by TrialPositions.lua. This
    -- callable hook refreshes the active custom assignment without registering
    -- duplicate listeners or rebuilding the UI more than once per event burst.
    TP.RefreshActiveCustomAssignments = function(skipUI, requestedMechanicId)
        if not TP.UI then return false end
        -- Background role refreshes are deliberately scoped to the one custom
        -- assignment the user selected in MY ASSIGNMENTS. Never walk every
        -- saved custom mechanic for the trial.
        local mechanicId = requestedMechanicId or TP.UI.customLastMechanicId
        if not mechanicId or TP.UI.activeTab ~= "builtIn" then return false end
        local trialKey = TP.UI.myAssignmentsTrialKey
        if not trialKey then return false end

        local savedTrial = TP.SV.customAssignments[trialKey]
        if type(savedTrial) ~= "table" or type(savedTrial[mechanicId]) ~= "table" then
            return false
        end

        local mechanic = findMechanic(trialKey, mechanicId)
        if not mechanic then return false end
        TP.AssignCustomMechanic(trialKey, mechanicId, true, false)

        if not skipUI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        return true
    end
end
