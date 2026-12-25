-- TrialPositions_Custom.lua
-- User-created assignments for built-in Trials and the independent Non-Trials profile.
-- Built-in Trial definitions and their assignment logic remain owned by Data.lua and Core.lua.

TrialPositions = TrialPositions or {}
local TP = TrialPositions

local ROLE_ORDER = { "tank", "healer", "dps", "any" }
local ROLE_LABELS = { tank = "Tank", healer = "Healer", dps = "DD", any = "Any" }
local NON_TRIALS_KEY = "non-trials"
local NON_TRIALS_LABEL = "Non-Trials"
TP.NON_TRIALS_KEY = NON_TRIALS_KEY
TP.NON_TRIALS_LABEL = NON_TRIALS_LABEL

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

local function formatCount(count, singular, plural)
    local value = math.max(0, math.floor(tonumber(count) or 0))
    return tostring(value) .. " " .. (value == 1 and singular or (plural or (singular .. "s")))
end

-- Keep every auxiliary window on one predictable frame and content grid.
-- The list/editor scroll areas end above the shared bottom action row.
local CHILD_WINDOW_WIDTH = 640
local CHILD_WINDOW_HEIGHT = 620
local CHILD_WINDOW_MARGIN = 18
local CHILD_WINDOW_CONTENT_WIDTH = CHILD_WINDOW_WIDTH - (CHILD_WINDOW_MARGIN * 2)
local CHILD_WINDOW_LIST_TOP = 104
local CHILD_WINDOW_FOOTER_Y = 570
local CHILD_WINDOW_FOOTER_HEIGHT = 32
local CHILD_WINDOW_CONTENT_BOTTOM = CHILD_WINDOW_FOOTER_Y - 20
local CHILD_WINDOW_LIST_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_LIST_TOP
local CHILD_WINDOW_EDITOR_LIST_TOP = 210
local CHILD_WINDOW_EDITOR_LIST_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_EDITOR_LIST_TOP
local CHILD_WINDOW_TRANSFER_EDIT_TOP = 126
local CHILD_WINDOW_TRANSFER_EDIT_HEIGHT = CHILD_WINDOW_CONTENT_BOTTOM - CHILD_WINDOW_TRANSFER_EDIT_TOP

local customThemedFont = TP.GetThemedFont

local customPlainFont = TP.GetPlainThemedFont

local function formatTransferNumber(value)
    local digits = tostring(math.floor(tonumber(value) or 0))
    local formatted = digits:reverse():gsub("(%d%d%d)", "%1,"):reverse()
    return (formatted:gsub("^,", ""))
end

-- Spacing tokens for the Create New panel. Horizontal button gutters are owned
-- by UI.PANEL_GRID_GAP so tabs and action rows cannot drift apart.
local CREATE_PANEL_LAYOUT = {
    topInset = 10,
    headingHeight = 20,
    headingGap = 6,
    buttonHeight = 26,
    rowGap = 6,
    bottomPadding = 8,
}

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

-- Narrow internal contract consumed by TrialPositions_Custom_Transfer.lua.
-- Keep this surface limited to operations that must share Core invariants.
TP.Custom = TP.Custom or {}
TP.Custom._NormalizeRequiredRole = normalizeRequiredRole
TP.Custom._EnsureTables = ensureTables
TP.Custom._CreateMechanicId = function()
    return makeId("mechanic_", "nextCustomMechanicId")
end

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
    -- Lookup must not create an empty destination group as a side effect.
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

local function getGroupPlayers(onlineFirst)
    -- Automatic role-aware filling and shuffling use only players with a
    -- supported selected role. Explicit manual overrides use the full roster.
    local players = {}
    local snapshot = TP.GetGroupSnapshot()
    local members = onlineFirst and snapshot.onlineFirstPlayers or snapshot.players
    for _, member in ipairs(members) do
        if member.role then
            players[#players + 1] = {
                name = member.name,
                role = member.role,
                unitTag = member.unitTag,
                isOnline = member.isOnline,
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
    -- Normal fills prioritize online, role-confirmed candidates. Shuffles keep
    -- the established random candidate flow instead of favoring connection state.
    local players = getGroupPlayers(not shuffle)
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
        if unlockOverrides then assignment.locked = false end
    end

    -- Reserve every still-valid assignment before considering any vacancy.
    -- Explicit locks get first claim; ties follow role priority so malformed
    -- duplicates prefer an exact-role slot over Any. This prevents a player
    -- in a later row from being consumed by an earlier empty slot on refresh.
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
        -- Preserve an existing occupant while ESO temporarily has no resolved
        -- role for that group member. The next role update validates the slot;
        -- an unknown role must not create a vacancy and shift other players.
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
        assignment.role = definition.role -- required slot role
    end

    -- Separate role-specific vacancies from Any vacancies. Exact-role slots
    -- receive eligible players first; Any may use only the remaining roster.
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
                if not used[player.name] then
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
                    if not used[player.name]
                        and roleMatches(mechanic.positions[slotIndex].role, player.role) then
                        eligible[#eligible + 1] = player
                    end
                end
                TP.ShuffleTable(eligible)
                candidate = eligible[1]
            else
                for _, player in ipairs(players) do
                    if not used[player.name]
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

    -- This order is intentional and applies to initial fills and shuffles alike.
    fillOpenSlots(roleSpecificOpenSlots)
    fillOpenSlots(anyOpenSlots)

    saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.lastCustomMechanicShown = mechanicId

    local message = TP.FormatPositions(assignments)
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

    -- Manual custom assignment uses the same complete roster snapshot as the
    -- built-in manual picker. Role filtering belongs to automatic assignment;
    -- an explicit player choice is allowed to cross roles.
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
            TP.NotifyWarning("TP-ASSIGN-001")
            return false
        end

        local sourceAssignment = working[sourceIndex]
        if sourceAssignment.locked then
            TP.NotifyWarning("TP-ASSIGN-002")
            return false
        elseif targetAssignment.locked then
            TP.NotifyWarning("TP-ASSIGN-002")
            return false
        end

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
            TP.NotifyWarning(nil, displacedName .. " is now unassigned because no empty position was available. Add a position or assign them manually.")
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

local function releaseWindowEditFocus(window)
    if TP.UI and TP.UI.ReleaseChildWindowFocus then
        return TP.UI:ReleaseChildWindowFocus(window)
    end
    return false
end

-- Import, export, organize, bin and editor dialogs are independent top-level
-- windows so their full screen-space bounds remain mouse-interactive. UI owns
-- their visibility, focus and camera-UI lifecycle alongside the main panel.
local function showChildWindow(window)
    TP.UI:ShowChildWindow(window)
end

local function hideChildWindow(window)
    TP.UI:HideChildWindow(window)
end

local function setChildWindowEscapeHandler(edit, parentWindow)
    edit:SetHandler("OnEscape", function()
        TP.UI:CancelActiveChildWindow(parentWindow)
    end)
end

local function createEditBox(parent, text, x, y, width, height, maxChars, poolUI, backdropPoolKey, editPoolKey, escapeWindow)
    local palette = TP.UI and TP.UI:GetPalette() or nil
    local backdrop = poolUI and poolUI:AcquireListControl(parent, CT_BACKDROP, backdropPoolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BACKDROP)
    backdrop:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    backdrop:SetDimensions(width, height)
    backdrop:SetCenterColor(unpack(palette and (palette.editBackground or palette.row) or {0.12, 0.13, 0.16, 1}))
    backdrop:SetEdgeColor(unpack(palette and (palette.editBorder or palette.rowEdge) or {0.45, 0.48, 0.54, 1}))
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
    edit.tpKeyboardAllowed = true
    edit:SetKeyboardEnabled(false)
    edit:SetEditEnabled(true)
    edit:SetColor(unpack(palette and palette.text or {0.94, 0.95, 0.98, 1}))
    if TP.UI and TP.UI.StyleEditableField then TP.UI:StyleEditableField(edit, backdrop, palette, true) end
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    setChildWindowEscapeHandler(edit, escapeWindow or parent)
    edit.background = backdrop
    return edit
end

local function setCustomButtonEnabled(button, enabled, palette)
    if not button then return false end
    local isEnabled = enabled == true
    button.tpDisabled = not isEnabled
    -- All button families share the same native enabled/input state and Stable
    -- disabled alpha. The custom backdrop/label colors below remain theme-aware.
    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, isEnabled)
    else
        button:SetEnabled(isEnabled)
        button:SetMouseEnabled(isEnabled)
        button:SetAlpha(isEnabled and 1 or 0.42)
    end
    palette = palette or (TP.UI and TP.UI.GetPalette and TP.UI:GetPalette())
    if palette then
        if button.bg then
            button.bg:SetCenterColor(unpack(palette.row))
            button.bg:SetEdgeColor(unpack(palette.rowEdge))
        end
        if button.label then
            button.label:SetColor(unpack(isEnabled and palette.text or (palette.zoneText or palette.section)))
        end
    end
    return true
end

local function createButton(parent, text, x, y, width, height, callback, poolUI, poolKey)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, x, y)
    button:SetDimensions(width, height)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button.tpDisabled = false
    -- Reset pooled controls to the shared active baseline before reuse.
    if TP.UI and TP.UI.SetButtonEnabled then
        TP.UI:SetButtonEnabled(button, true)
    else
        button:SetEnabled(true)
        button:SetMouseEnabled(true)
        button:SetAlpha(1)
    end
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
        if control.tpDisabled then return end
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
        if not currentPalette then return end
        control.bg:SetCenterColor(unpack(currentPalette.hoverRow or currentPalette.row))
        control.bg:SetEdgeColor(unpack(currentPalette.hoverEdge or currentPalette.rowEdge))
        control.label:SetColor(unpack(currentPalette.hoverText or currentPalette.text))
    end)
    button:SetHandler("OnMouseExit", function(control)
        local currentPalette = TP.UI and TP.UI.GetPalette and TP.UI:GetPalette()
        if not currentPalette then return end
        setCustomButtonEnabled(control, not control.tpDisabled, currentPalette)
    end)
    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside and not control.tpDisabled and callback then
            callback()
        end
    end)
    return button
end

local function createSelectionToolbarButtons(parent, selectAllCallback, clearCallback,
    poolUI, selectAllPoolKey, clearPoolKey)
    local clearWidth, selectAllWidth, gap, rightInset = 66, 94, 8, 18
    local rightEdge = parent:GetWidth() - rightInset
    local clearButton = createButton(parent, "Clear", rightEdge - clearWidth, 68,
        clearWidth, 28, clearCallback, poolUI, clearPoolKey)
    local selectAllButton = createButton(parent, "Select all",
        rightEdge - clearWidth - gap - selectAllWidth, 68,
        selectAllWidth, 28, selectAllCallback, poolUI, selectAllPoolKey)
    return selectAllButton, clearButton
end

local function applyWindowPalette(window, titleText, windowWidth, windowHeight)
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or CHILD_WINDOW_WIDTH
    windowHeight = tonumber(windowHeight) or CHILD_WINDOW_HEIGHT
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

    local footerDivider = WINDOW_MANAGER:CreateControl(nil, window, CT_BACKDROP)
    footerDivider:SetDimensions(windowWidth - (CHILD_WINDOW_MARGIN * 2), 1)
    footerDivider:SetAnchor(TOPLEFT, window, TOPLEFT, CHILD_WINDOW_MARGIN, CHILD_WINDOW_CONTENT_BOTTOM + 4)
    footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
    footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    footerDivider:SetEdgeTexture(nil, 1, 1, 1)
    window.footerDivider = footerDivider

end

local function applySavedWindowOpacity(window)
    if TP.UI and TP.UI.ApplyAuxiliaryWindowOpacity then
        TP.UI:ApplyAuxiliaryWindowOpacity(window)
    elseif window and window.SetAlpha then
        local opacity = TP.UI and TP.UI.GetWindowOpacityValue
            and TP.UI:GetWindowOpacityValue() or 95
        window:SetAlpha(opacity / 100)
    end
end

local function refreshWindowPalette(window, titleText, windowWidth, windowHeight)
    if not window then return end
    local palette = TP.UI:GetPalette()
    windowWidth = tonumber(windowWidth) or CHILD_WINDOW_WIDTH
    windowHeight = tonumber(windowHeight) or CHILD_WINDOW_HEIGHT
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
    if window.footerDivider then
        window.footerDivider:SetDimensions(windowWidth - (CHILD_WINDOW_MARGIN * 2), 1)
        window.footerDivider:SetCenterColor(unpack(palette.backgroundEdge))
        window.footerDivider:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    if window.headerLabel then
        window.headerLabel:SetText(titleText or "")
        window.headerLabel:SetColor(unpack(palette.title))
        window.headerLabel:SetFont(customPlainFont("ZoFontWinH4"))
    end
end

local function prepareStandardChildWindow(window, titleText)
    if not window then return false end
    window:SetClampedToScreen(true)
    window:ClearAnchors()
    window:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    refreshWindowPalette(window, titleText, CHILD_WINDOW_WIDTH, CHILD_WINDOW_HEIGHT)
    return true
end

local function refreshButtonBasePalette(button, palette)
    if not button or not palette then return end
    setCustomButtonEnabled(button, not button.tpDisabled, palette)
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
    for _, item in ipairs(TP.GetSortedTrialZones()) do
        table.insert(options, {
            key = "zone:" .. tostring(item.zoneId),
            name = item.name,
            label = item.name,
            zoneId = tonumber(item.zoneId),
            kind = "builtin",
        })
    end
    table.insert(options, {
        key = NON_TRIALS_KEY,
        name = NON_TRIALS_LABEL,
        label = NON_TRIALS_LABEL,
        kind = "nonTrials",
    })
    return options
end

local function getSuggestedAssignmentTrialKey()
    local UI = TP.UI
    local savedKey = UI and UI.myAssignmentsTrialKey
    -- The footer selector is the current profile context. Do not replace an
    -- intentional Non-Trials selection with the last real ESO zone ID.
    if savedKey == NON_TRIALS_KEY then return savedKey end
    local currentZoneId = UI and UI.GetSelectedZoneId and UI:GetSelectedZoneId()
        or TP.GetCurrentPlayerTrialZoneId()
    if currentZoneId and TP.GetTrialData(currentZoneId) then
        return "zone:" .. tostring(currentZoneId)
    end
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
    -- Use the shared high-tier popup layer: the editor itself is DT_MEDIUM,
    -- so the list must render above it regardless of parent draw-level changes.
    TP.UI:ConfigurePopupWindow(dropdown, 100)

    local bg = WINDOW_MANAGER:CreateControl(nil, dropdown, CT_BACKDROP)
    bg:SetAnchorFill(dropdown)
    bg:SetDrawLevel(0)
    bg:SetEdgeTexture(nil, 1, 1, 1)

    dropdown.bg = bg
    dropdown.rows = {}
    editor.trialMenu = dropdown
    if TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(dropdown) end

    local fragment = ZO_HUDFadeSceneFragment:New(dropdown, nil, 0)
    fragment:SetConditional(function()
        return editor.trialMenuOpen == true and not editor:IsControlHidden()
    end)
    HUD_SCENE:AddFragment(fragment)
    HUD_UI_SCENE:AddFragment(fragment)
    editor.trialMenuFragment = fragment
    dropdown:SetHandler("OnHide", function()
        editor.trialMenuOpen = false
    end)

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
        if type(row.trialKey) ~= "string" then return end
        editor.trialKey = row.trialKey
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

    local groups = getAssignmentTrialOptions()
    if #groups == 0 then return end

    local palette = ui:GetPalette()
    local rootLeft = (GuiRoot.GetLeft and GuiRoot:GetLeft()) or 0
    local rootTop = (GuiRoot.GetTop and GuiRoot:GetTop()) or 0
    local rootWidth = (GuiRoot.GetWidth and GuiRoot:GetWidth()) or 1920
    local rootHeight = (GuiRoot.GetHeight and GuiRoot:GetHeight()) or 1080
    local screenMargin = 4
    local requestedWidth = anchor.GetWidth and anchor:GetWidth() or 444
    local width = math.min(requestedWidth, math.max(80, rootWidth - screenMargin * 2))
    local padding, rowHeight, rowGap = 6, 25, 1
    local rowStep = rowHeight + rowGap
    local popupHeight = (#groups * rowStep) - rowGap + (padding * 2)
    if ui.SetBackdropPalette then
        ui:SetWindowSurfaceOpacity(dropdown.bg, palette.background, palette.backgroundEdge)
    else
        dropdown.bg:SetCenterColor(unpack(palette.background))
        dropdown.bg:SetEdgeColor(unpack(palette.backgroundEdge))
    end
    dropdown:SetDimensions(width, popupHeight)

    for index, group in ipairs(groups) do
        local row = ensureAssignmentTrialMenuRow(editor, index)
        row.palette = palette
        row.trialKey = group.key
        row.zoneId = group.zoneId
        row.name = group.name
        row.isHovered = false
        row.isSelected = editor.trialKey == group.key
        row.button:ClearAnchors()
        row.button:SetAnchor(TOPLEFT, dropdown, TOPLEFT, padding, padding + ((index - 1) * rowStep))
        row.button:SetDimensions(width - (padding * 2), rowHeight)
        row.label:SetText(group.name)
        row.button:SetHidden(false)
        updateAssignmentTrialMenuRow(row)
    end

    for index = #groups + 1, #dropdown.rows do
        dropdown.rows[index].button:SetHidden(true)
    end

    dropdown:ClearAnchors()
    local anchorLeft = anchor.GetLeft and anchor:GetLeft() or rootLeft + screenMargin
    local anchorRight = anchor.GetRight and anchor:GetRight() or (anchorLeft + width)
    local anchorTop = anchor.GetTop and anchor:GetTop() or rootTop + 100
    local anchorBottom = anchor.GetBottom and anchor:GetBottom() or (anchorTop + 24)
    local x = anchorLeft
    if x + width > rootLeft + rootWidth - screenMargin then
        x = rootLeft + rootWidth - width - screenMargin
    end
    x = math.max(rootLeft + screenMargin, math.min(x, rootLeft + rootWidth - width - screenMargin))
    local y = anchorBottom + 3
    if y + popupHeight > rootTop + rootHeight - screenMargin then
        y = anchorTop - popupHeight - 3
    end
    y = math.max(rootTop + screenMargin, math.min(y, rootTop + rootHeight - popupHeight - screenMargin))
    dropdown:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, x - rootLeft, y - rootTop)

    if ui.GetWindowRootAlpha then
        dropdown:SetAlpha(ui:GetWindowRootAlpha())
    else
        local opacity = ui.GetWindowOpacityValue and ui:GetWindowOpacityValue() or 95
        dropdown:SetAlpha(opacity / 100)
    end
    if not ui:CanShowTransientPopup(editor) then return end
    editor.trialMenuOpen = true
    dropdown:SetHidden(false)
    if dropdown.BringToTop then dropdown:BringToTop() end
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
        hideChildWindow(editor)
        return
    end
    if not editor then
        editor = TP.UI:CreateChildWindow("TrialPositionsCustomMechanicEditor")
        TP.CustomMechanicEditor = editor
        if UI.RegisterScalableMenu then UI:RegisterScalableMenu(editor) end
        editor:SetHandler("OnHide", function()
            hideAssignmentTrialMenu(editor)
            if UI.HideThemedMenuForParent then
                UI:HideThemedMenuForParent(editor)
            end
        end)
    end
    releaseWindowEditFocus(editor)
    hideAssignmentTrialMenu(editor)
    prepareStandardChildWindow(editor, mechanic and "EDIT CUSTOM ASSIGNMENT" or "CREATE CUSTOM ASSIGNMENT")
    -- Reuse the editor's controls across openings instead of leaving hidden
    -- controls attached to the UI tree after each edit session.
    UI:BeginListControlReuse()
    for _, control in ipairs(editor.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    editor.controls = {}
    editor.rows = {}
    applySavedWindowOpacity(editor)
    local scrollOk, scrollError = ensureDialogScrollContainer(
        editor, "TrialPositionsCustomEditorScrollViewport", CHILD_WINDOW_MARGIN,
        CHILD_WINDOW_EDITOR_LIST_TOP, CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_EDITOR_LIST_HEIGHT)
    if not scrollOk then
        hideChildWindow(editor)
        TP.NotifyError("TP-CUSTOM-001")
        return
    end
    showChildWindow(editor)

    local palette = UI:GetPalette()
    local values = mechanic and copyTable(mechanic) or {
        title = "", positions = {{name = "", role = "dps"}}
    }
    local initialTrialKey = trialKey or getSuggestedAssignmentTrialKey()
    if not initialTrialKey or not TP.GetCustomTrialName(initialTrialKey)
        or not splitTrialKey(initialTrialKey) then
        hideChildWindow(editor)
        TP.NotifyWarning(nil, "Select a supported group before adding a custom assignment.")
        return
    end

    editor.trialKey = initialTrialKey
    editor.sourceTrialKey = trialKey
    editor.mechanicId = mechanic and mechanic.id or nil
    editor.positionValues = values.positions or {}

    local selectedTrialLabel = TP.GetCustomTrialName(initialTrialKey) or "Select Group"

    table.insert(editor.controls, createLabel(editor, "GROUP", 18, 48, 120, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorTrialLabel"))
    editor.trialButton = createButton(editor, selectedTrialLabel .. "  v", 18, 70, CHILD_WINDOW_CONTENT_WIDTH, 28, function()
        if editor.mechanicId then
            TP.NotifyWarning(nil, "The group cannot be changed while editing an existing custom assignment.")
            return
        end
        showAssignmentTrialMenu(editor.trialButton, editor)
    end, UI, "editorTrialButton")
    table.insert(editor.controls, editor.trialButton)

    table.insert(editor.controls, createLabel(editor, "ASSIGNMENT NAME", 18, 108, 260, 22,
        "ZoFontGameSmall", palette.section, nil, UI, "editorAssignmentNameLabel"))
    editor.titleEdit = createEditBox(editor, values.title, 18, 130, 440, 28, 64,
        UI, "editorTitleBackdrop", "editorTitleEditBox")
    table.insert(editor.controls, editor.titleEdit.background)
    table.insert(editor.controls, editor.titleEdit)
    table.insert(editor.controls, createLabel(editor, "POSITIONS",
        18, 164, CHILD_WINDOW_CONTENT_WIDTH, 18, "ZoFontGameSmall", palette.section, nil, UI, "editorPositionsHeading"))
    table.insert(editor.controls, createLabel(editor,
        "One player per row · set a role · use ↑/↓ to reorder",
        18, 183, CHILD_WINDOW_CONTENT_WIDTH, 18, "ZoFontGameSmall", palette.text, nil, UI, "editorPositionsHelpLabel"))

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
        local entries = {}
        local function addTemplateEntry(label, source, includeRoleSlots)
            entries[#entries + 1] = {
                label = label,
                callback = function()
                    local roleSlots = includeRoleSlots
                        and source.assignment and source.assignment.roleSlots or nil
                    local copied = getTemplatePositions(source.positions, roleSlots)
                    if #copied == 0 then TP.NotifyWarning(nil, "This template has no positions to copy.") return end
                    if #copied > 12 then
                        TP.NotifyWarning(nil, "This template has more than 12 positions and cannot be copied. Use a smaller template.")
                        return
                    end
                    editor.positionValues = copied
                    if editor.rebuildRows then editor.rebuildRows(true) end
                end,
            }
        end

        if trial then
            for _, mechanicKey in ipairs(TP.GetMechanicOrder(zoneId) or {}) do
                local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
                if definition and type(definition.positions) == "table" then
                    addTemplateEntry("Built-in: " .. tostring(mechanicKey), definition, true)
                end
            end
        end

        for _, mechanic in ipairs(TP.GetCustomMechanics(editor.trialKey)) do
            if mechanic and type(mechanic.positions) == "table" then
                addTemplateEntry("Custom: " .. tostring(mechanic.title or "Untitled"), mechanic)
            end
        end

        if #entries == 0 then
            TP.NotifyInfo("There are no saved templates for this group yet.")
            return
        end
        UI:ShowThemedMenu(anchor, entries, {width = 260, parentWindow = editor})
    end

    local templateButton
    templateButton = createButton(editor, "Copy Template", 470, 130, 152, 28, function()
        showTemplateMenu(templateButton)
    end, UI, "editorCopyTemplateButton")
    table.insert(editor.controls, templateButton)

    local rebuildRows
    rebuildRows = function(skipSync, scrollState)
        if not skipSync then syncPositionValues() end
        if not scrollState then
            scrollState = UI:CaptureSemanticScrollState(editor.scrollArea, editor.rowControls or {})
        end
        -- A row has several pooled controls (label, edit box, backdrop, role
        -- and action buttons). Hide every control before reusing the pools so
        -- shrinking the row count cannot leave orphaned controls visible.
        for _, row in ipairs(editor.rows or {}) do
            for _, control in ipairs(row.controls or {}) do
                if control and control.SetHidden then control:SetHidden(true) end
            end
        end
        editor.rows = {}
        editor.rowControls = {}
        UI:BeginListControlReuse()
        editor.controls = {}
        for _, control in ipairs(editor.baseControls or {}) do
            table.insert(editor.controls, control)
        end
        local startY = 4
        for index, position in ipairs(editor.positionValues) do
            local positionIndex = index
            local rowPosition = position
            local y = startY + (positionIndex - 1) * 31
            local numberLabel = createLabel(editor.scrollChild, tostring(positionIndex) .. ".", 0, y, 20, 26,
                "ZoFontGameSmall", palette.section, TEXT_ALIGN_CENTER, UI, "editorPositionNumber")
            local edit = createEditBox(editor.scrollChild, rowPosition.name, 26, y, 350, 26, 48,
                UI, "editorPositionBackdrop", "editorPositionEditBox", editor)
            edit:SetHandler("OnTextChanged", function(control)
                rowPosition.name = control:GetText() or ""
            end)
            local role = normalizeRequiredRole(rowPosition.role)
            rowPosition.role = role
            local roleButton
            roleButton = createButton(editor.scrollChild, ROLE_LABELS[role] .. "  v", 386, y, 98, 26, function()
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
            local upButton = createButton(editor.scrollChild, "↑", 492, y, 32, 26, function()
                if positionIndex <= 1 then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex - 1] =
                    editor.positionValues[positionIndex - 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionUpButton")
            local downButton = createButton(editor.scrollChild, "↓", 530, y, 32, 26, function()
                if positionIndex >= #editor.positionValues then return end
                syncPositionValues()
                editor.positionValues[positionIndex], editor.positionValues[positionIndex + 1] =
                    editor.positionValues[positionIndex + 1], editor.positionValues[positionIndex]
                rebuildRows(true)
            end, UI, "editorPositionDownButton")
            setCustomButtonEnabled(upButton, positionIndex > 1, palette)
            setCustomButtonEnabled(downButton, positionIndex < #editor.positionValues, palette)
            local removeButton = createButton(editor.scrollChild, "×", 568, y, 32, 26, function()
                if #editor.positionValues <= 1 then return end
                syncPositionValues()
                table.remove(editor.positionValues, positionIndex)
                rebuildRows(true)
            end, UI, "editorPositionRemoveButton")
            setCustomButtonEnabled(removeButton, #editor.positionValues > 1, palette)
            local scrollAnchorKey = "editor-position:" .. tostring(rowPosition)
            numberLabel.tpScrollAnchorKey = scrollAnchorKey
            numberLabel.tpScrollAnchorY = y
            numberLabel.tpScrollAnchorHeight = 26
            table.insert(editor.rowControls, numberLabel)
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
        if editor.addButton then
            setCustomButtonEnabled(editor.addButton, #editor.positionValues < 12, palette)
        end
        editor.contentHeight = math.max(CHILD_WINDOW_EDITOR_LIST_HEIGHT, startY + #editor.positionValues * 31 + 8)
        editor.scrollChild:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, editor.contentHeight)
        ZO_Scroll_UpdateScrollBar(editor.scrollViewport, true)
        if UI.HideScrollDecorationsFor then
            UI:HideScrollDecorationsFor(editor.scrollViewport, editor.scrollArea)
        end
        UI:RestoreSemanticScrollState(
            editor.scrollViewport, editor.scrollArea, editor.rowControls, scrollState)
    end
    editor.rebuildRows = rebuildRows

    editor.addButton = createButton(editor, "+ Add Position", 18, CHILD_WINDOW_FOOTER_Y, 160, CHILD_WINDOW_FOOTER_HEIGHT, function()
        if #editor.positionValues >= 12 then return end
        table.insert(editor.positionValues, {name = "", role = "dps"})
        rebuildRows()
    end, UI, "editorAddButton")
    setCustomButtonEnabled(editor.addButton, #editor.positionValues < 12, palette)
    editor.saveButton = createButton(editor, "Save", 450, CHILD_WINDOW_FOOTER_Y, 82, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local title = TP.TrimText(editor.titleEdit:GetText(), 64)
        if title == "" then TP.NotifyWarning(nil, "Enter a name for this custom assignment first.") return end
        if not TP.GetCustomTrialName(editor.trialKey) then
            TP.NotifyWarning(nil, "Select a supported group for this custom assignment.")
            return
        end
        local positions = {}
        for _, row in ipairs(editor.rows) do
            local name = TP.TrimText(row.edit:GetText(), 48)
            if name == "" then TP.NotifyWarning(nil, "Enter a name for every position before saving.") return end
            local originalIndex = #positions + 1
            local source = editor.positionValues[originalIndex]
            local role = normalizeRequiredRole(source and source.role)
            table.insert(positions, {name = name, role = role})
        end
        if #positions == 0 then TP.NotifyWarning(nil, "Add at least one position before saving this assignment.") return end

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
        hideChildWindow(editor)
        if targetTrialKey == NON_TRIALS_KEY then
            UI.nonTrialsLastMechanicId = saved.id
            UI.customLastMechanicId = nil
            UI.activeTab = "builtIn"
            UI.myAssignmentsTrialKey = NON_TRIALS_KEY
            TP.SV.myAssignmentsTrialKey = NON_TRIALS_KEY
            UI.zoneSelectionSource = "manual"
        else
            UI.customLastMechanicId = saved.id
            UI.activeTab = "builtIn"
            local targetZoneId = TP.GetCustomTrialZoneId(targetTrialKey)
            if targetZoneId then
                UI.selectedZoneId = targetZoneId
                UI.zoneSelectionSource = "manual"
            end
            UI.myAssignmentsTrialKey = targetTrialKey
            TP.SV.myAssignmentsTrialKey = targetTrialKey
        end
        UI:PopulateMechanicList()
        local organizer = TP.CustomAssignmentManagerWindow
        if organizer and organizer.refresh then organizer.refresh() end
    end, UI, "editorSaveButton")
    editor.cancelButton = createButton(editor, "Cancel", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideAssignmentTrialMenu(editor)
        hideChildWindow(editor)
    end, UI, "editorCancelButton")
    table.insert(editor.controls, editor.addButton)
    table.insert(editor.controls, editor.saveButton)
    table.insert(editor.controls, editor.cancelButton)
    editor.baseControls = {}
    for _, control in ipairs(editor.controls) do
        table.insert(editor.baseControls, control)
    end
    rebuildRows(true, {offset = 0, anchors = {}})
    -- Match the transfer window: start with an edit box focused so Escape
    -- reaches the shared child-window cancellation handler immediately.
    if editor.titleEdit and editor.titleEdit.TakeFocus then
        editor.titleEdit:TakeFocus()
    end
end

local function openTransferWindow(mode, exportText, trialKey, toggleSameMode)
    local transfer = TP.CustomTransferWindow
    if toggleSameMode and transfer and not transfer:IsHidden() and transfer.mode == mode then
        hideChildWindow(transfer)
        return
    end
    if not transfer then
        transfer = TP.UI:CreateChildWindow("TrialPositionsCustomTransferWindow")
        TP.CustomTransferWindow = transfer
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(transfer) end
    end
    releaseWindowEditFocus(transfer)
    for _, control in ipairs(transfer.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    transfer.controls = {}
    TP.UI:BeginListControlReuse()
    transfer.mode = mode
    prepareStandardChildWindow(transfer,
        mode == "export" and "EXPORT CUSTOM ASSIGNMENTS" or "IMPORT CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(transfer)
    showChildWindow(transfer)
    local palette = TP.UI:GetPalette()
    local instruction = mode == "export"
        and "The code is selected. Press Ctrl+C to copy it, then close this window."
        or "Imports are all-or-nothing."
    local instructionLabel = createLabel(transfer, instruction, CHILD_WINDOW_MARGIN, 46, CHILD_WINDOW_CONTENT_WIDTH, 20,
        "ZoFontGameSmall", palette.text, nil, TP.UI, "transferInstructionLabel")
    table.insert(transfer.controls, instructionLabel)

    local limits = TP.TPA_TRANSFER_LIMITS or {
        maxChars = 28000, importEditMaxChars = 28001,
        estimatedAssignmentsMin = 90, estimatedAssignmentsMax = 150,
    }
    local limitInfo = createLabel(transfer,
        "ESO EditControl: approx. 30,000 characters · TrialPositions safe limit: "
            .. formatTransferNumber(limits.maxChars) .. " per code",
        CHILD_WINDOW_MARGIN, 67, CHILD_WINDOW_CONTENT_WIDTH, 17,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferLimitInfoLabel")
    table.insert(transfer.controls, limitInfo)
    local estimateInfo = createLabel(transfer,
        "Approx. " .. tostring(limits.estimatedAssignmentsMin) .. "–"
            .. tostring(limits.estimatedAssignmentsMax)
            .. " typical Custom Assignments; capacity varies with positions and name lengths.",
        CHILD_WINDOW_MARGIN, 84, CHILD_WINDOW_CONTENT_WIDTH, 17,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferEstimateInfoLabel")
    table.insert(transfer.controls, estimateInfo)
    local sizeLabel = createLabel(transfer, "", CHILD_WINDOW_MARGIN, 102, CHILD_WINDOW_CONTENT_WIDTH, 18,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "transferSizeLabel")
    table.insert(transfer.controls, sizeLabel)

    local editBackdrop = TP.UI:AcquireListControl(transfer, CT_BACKDROP, "transferEditBackdrop")
    editBackdrop:SetAnchor(TOPLEFT, transfer, TOPLEFT, CHILD_WINDOW_MARGIN, CHILD_WINDOW_TRANSFER_EDIT_TOP)
    editBackdrop:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_TRANSFER_EDIT_HEIGHT)
    editBackdrop:SetEdgeTexture(nil, 1, 1, 1)
    table.insert(transfer.controls, editBackdrop)

    local edit = TP.UI:AcquireListControl(transfer, CT_EDITBOX, "transferEditBox")
    edit:SetHandler("OnTextChanged", nil)
    edit:SetAnchor(TOPLEFT, transfer, TOPLEFT, CHILD_WINDOW_MARGIN + 5, CHILD_WINDOW_TRANSFER_EDIT_TOP + 4)
    edit:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH - 10, CHILD_WINDOW_TRANSFER_EDIT_HEIGHT - 8)
    edit:SetFont(customPlainFont("ZoFontGame"))
    -- Keep one sentinel character above the accepted maximum. If ESO truncates
    -- a larger paste at this field boundary, the importer can report the
    -- specific import-size warning instead of a missing-checksum warning.
    edit:SetMaxInputChars(mode == "import" and limits.importEditMaxChars or limits.maxChars)
    edit:SetMultiLine(true)
    if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
    edit:SetMouseEnabled(true)
    edit.tpKeyboardAllowed = true
    edit:SetKeyboardEnabled(false)
    edit:SetEditEnabled(true)
    if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
    edit:SetColor(unpack(palette.text))
    if TP.UI.StyleEditableField then TP.UI:StyleEditableField(edit, editBackdrop, palette, true) end
    edit:SetText(exportText or "")
    local importMatchingButton
    local function updateTransferSizeLabel()
        local currentText = edit:GetText() or ""
        local currentLength = #currentText
        local overLimit = currentLength > limits.maxChars
        local modeLabel = mode == "export" and "Export size" or "Import size"
        local status = modeLabel .. ": " .. tostring(currentLength) .. " / "
            .. formatTransferNumber(limits.maxChars) .. " characters"
        if overLimit then
            status = status .. (mode == "import"
                and " · This code is too large to import"
                or " · This export is too large")
        end
        sizeLabel:SetText(status)
        sizeLabel:SetColor(unpack(overLimit and (palette.activeText or palette.section) or palette.section))
        if importMatchingButton then
            local hasInput = #TP.TrimText(currentText, limits.maxChars) > 0
            setCustomButtonEnabled(importMatchingButton, hasInput and not overLimit, palette)
        end
    end
    if mode == "import" then
        edit:SetHandler("OnTextChanged", updateTransferSizeLabel)
    end
    updateTransferSizeLabel()
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    setChildWindowEscapeHandler(edit, transfer)
    transfer.edit = edit
    table.insert(transfer.controls, edit)

    if mode == "export" then
        -- ESO does not expose a permitted add-on API for writing directly to
        -- the system clipboard. Keep the export code selected for the normal
        -- Ctrl+C action, and offer a truthful Select all helper instead of a
        -- misleading automated Copy button.
        local selectAllButton = createButton(transfer, "Select all", 430, CHILD_WINDOW_FOOTER_Y, 104, CHILD_WINDOW_FOOTER_HEIGHT, function()
            if edit.TakeFocus then edit:TakeFocus() end
            if edit.SelectAll then edit:SelectAll() end
        end, TP.UI, "transferSelectAllButton")
        local closeButton = createButton(transfer, "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
            hideChildWindow(transfer)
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
            if kind == "nonTrials" then
                UI.activeTab = "builtIn"
                UI.myAssignmentsTrialKey = NON_TRIALS_KEY
                TP.SV.myAssignmentsTrialKey = NON_TRIALS_KEY
                UI.nonTrialsLastMechanicId = nil
                UI.customLastMechanicId = nil
                UI.zoneSelectionSource = "manual"
            elseif kind == "zone" then
                UI.myAssignmentsTrialKey = destinationTrialKey
                TP.SV.myAssignmentsTrialKey = destinationTrialKey
                UI.selectedZoneId = value
                UI.zoneSelectionSource = "manual"
                UI.activeTab = "builtIn"
                UI.customLastMechanicId = nil
            end
        end

        importMatchingButton = createButton(transfer, "Import", 442, CHILD_WINDOW_FOOTER_Y, 92, CHILD_WINDOW_FOOTER_HEIGHT, function()
            local ok, result, destinationTrialKey, destinationTrialName, trialCount = TP.ImportCustomMechanics(edit:GetText())
            if not ok then
                TP.NotifyTransferIssue(result)
                return
            end
            focusImportedTrial(destinationTrialKey)
            hideChildWindow(transfer)
            TP.UI:PopulateMechanicList()
            if (tonumber(trialCount) or 1) > 1 then
                TP.NotifySuccess(formatCount(result, "custom assignment", "custom assignments")
                    .. " imported into " .. formatCount(trialCount, "group", "groups") .. ".")
            else
                TP.NotifySuccess(formatCount(result, "custom assignment", "custom assignments")
                    .. " imported into " .. tostring(destinationTrialName) .. ".")
            end
        end, TP.UI, "transferImportButton")
        local cancelButton = createButton(transfer, "Cancel", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
            hideChildWindow(transfer)
        end, TP.UI, "transferCancelButton")
        table.insert(transfer.controls, importMatchingButton)
        table.insert(transfer.controls, cancelButton)
        updateTransferSizeLabel()
    end

    -- Keep the import field focused from the moment the window opens. Its
    -- OnEscape handler is the edit-box path that cancels this child window.
    if mode == "import" and edit.TakeFocus then
        edit:TakeFocus()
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
    -- The former beta UI used a separate Non-Trials top-level tab. Retire that
    -- transient view state when loading the shared Trial selector layout.
    if UI.activeTab == "nonTrials" or UI.activeTab == nil then
        UI.activeTab = "builtIn"
    end

    local function applyTabAppearance(button, hovered)
        local palette = UI:GetPalette()
        local active = button.tab == UI.activeTab
        local bgColor, edgeColor, textColor
        if hovered then
            bgColor, edgeColor, textColor = palette.hoverRow, palette.hoverEdge, palette.hoverText
        elseif active then
            bgColor, edgeColor, textColor = palette.activeRow, palette.activeEdge, palette.text
        else
            bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
        end
        button.bg:SetCenterColor(unpack(bgColor))
        button.bg:SetEdgeColor(unpack(edgeColor))
        button.text:SetColor(unpack(textColor))
        button.text:SetFont(customThemedFont("BOLD_FONT", 12))
    end

    local function ensureAppearanceButton()
        if UI.appearanceButton then return UI.appearanceButton end
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(26, 24)
        button:SetMouseEnabled(true)
        if button.SetClickSound then button:SetClickSound("Click") end
        button:SetHidden(true)
        local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        bg:SetDrawLevel(7)
        local icon = WINDOW_MANAGER:CreateControl(nil, button, CT_TEXTURE)
        icon:SetDimensions(19, 19)
        icon:SetAnchor(CENTER, button, CENTER, 0, 0)
        icon:SetTexture("TrialPositions/data/textures/appearance_settings.dds")
        icon:SetDrawLevel(8)
        icon:SetMouseEnabled(false)
        if icon.SetAlpha then icon:SetAlpha(1) end
        button.bg, button.icon = bg, icon
        button:SetHandler("OnMouseEnter", function(control)
            local palette = UI:GetPalette()
            control.bg:SetCenterColor(unpack(palette.hoverRow))
            control.bg:SetEdgeColor(unpack(palette.hoverEdge))
            control.icon:SetColor(UI:GetReadableIconColor(
                palette.hoverRow, palette.hoverText or palette.text))
            if control.icon.SetAlpha then control.icon:SetAlpha(1) end
        end)
        button:SetHandler("OnMouseExit", function(control)
            local palette = UI:GetPalette()
            control.bg:SetCenterColor(unpack(palette.row))
            control.bg:SetEdgeColor(unpack(palette.rowEdge))
            control.icon:SetColor(UI:GetReadableIconColor(palette.row, palette.text))
            if control.icon.SetAlpha then control.icon:SetAlpha(1) end
        end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
            local appearance = TP.AppearanceWindow
            if appearance and not appearance:IsHidden() then
                if TP.UI and TP.UI.HideChildWindow then
                    TP.UI:HideChildWindow(appearance)
                else
                    appearance:SetHidden(true)
                end
                return
            end
            if TP.OpenSettings then TP.OpenSettings() end
        end)
        UI.appearanceButton = button
        return button
    end

    local function layoutTabs()
        local panelWidth = UI.window.GetWidth and UI.window:GetWidth() or 280
        local panelInset = tonumber(UI.PANEL_SIDE_INSET) or 8
        UI:LayoutWeightedPanelRow(UI.window, UI.customTabButtons or {},
            { 2, 1 }, math.max(120, panelWidth - (panelInset * 2)), panelInset, 40)
        local button = ensureAppearanceButton()
        button:ClearAnchors()
        button:SetAnchor(BOTTOMRIGHT, UI.window, BOTTOMRIGHT, -panelInset, -5)
        button:SetDimensions(30, 28)
        button:SetDrawLevel(6)
    end

    if UI.customTabButtons then
        local buttons = UI.customTabButtons
        local hasCurrentTabs = #buttons == 2
            and buttons[1] and buttons[2]
            and buttons[1].tab == "builtIn" and buttons[2].tab == "custom"
        if hasCurrentTabs then
            buttons[1].tpWidthWeight = 2
            buttons[2].tpWidthWeight = 1
            if buttons[1].text then buttons[1].text:SetText("YOUR ASSIGNMENTS") end
            layoutTabs()
            return
        end
        for _, button in ipairs(buttons) do
            if button and button.SetHidden then button:SetHidden(true) end
        end
    end

    UI.customTabButtons = {}
    local panelInset = tonumber(UI.PANEL_SIDE_INSET) or 8
    local contentViewport = UI.scrollViewport or UI.container
    contentViewport:ClearAnchors()
    contentViewport:SetAnchor(TOPLEFT, UI.window, TOPLEFT, panelInset, 66)

    local function addTab(label, tab)
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(1, 26)
        button:SetAnchor(TOPLEFT, UI.window, TOPLEFT, panelInset, 40)
        button:SetMouseEnabled(true)
        if button.SetClickSound then button:SetClickSound("Click") end
        local bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        bg:SetEdgeTexture(nil, 1, 1, 1)
        local text = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        text:SetAnchorFill(button)
        text:SetFont(customThemedFont("BOLD_FONT", 12))
        text:SetText(label)
        text:SetHorizontalAlignment(TEXT_ALIGN_CENTER)
        text:SetVerticalAlignment(TEXT_ALIGN_CENTER)
        button.bg, button.text, button.tab = bg, text, tab
        button.tpWidthWeight = 1
        button:SetHandler("OnMouseEnter", function(self) applyTabAppearance(self, true) end)
        button:SetHandler("OnMouseExit", function(self) applyTabAppearance(self, false) end)
        button:SetHandler("OnMouseUp", function(_, mouseButton, upInside)
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT or not upInside then return end
            if UI.activeTab == tab then return end
            if UI.activeTab == "builtIn" then UI:SaveMyAssignmentsScrollPosition() end
            if UI.OnMainTabChanged then
                UI:OnMainTabChanged()
            elseif UI.HideTransientPopups then
                UI:HideTransientPopups()
            end
            UI.activeTab = tab
            UI:ResetMainListScrollPosition()
            UI:PopulateMechanicList()
            if UI.UpdateCustomTabAppearance then UI:UpdateCustomTabAppearance() end
        end)
        table.insert(UI.customTabButtons, button)
    end

    addTab("YOUR ASSIGNMENTS", "builtIn")
    addTab("MANAGE", "custom")
    layoutTabs()

    function UI:UpdateCustomTabAppearance()
        for _, button in ipairs(self.customTabButtons or {}) do
            applyTabAppearance(button, false)
        end
        local isManageTab = self.activeTab == "custom"
        if self.versionLabel then self.versionLabel:SetHidden(not isManageTab) end
        if self.feedbackButton then self.feedbackButton:SetHidden(not isManageTab) end
        local button = self.appearanceButton
        if button then
            local palette = self:GetPalette()
            button.bg:SetCenterColor(unpack(palette.row))
            button.bg:SetEdgeColor(unpack(palette.rowEdge))
            button.icon:SetColor(UI:GetReadableIconColor(palette.row, palette.text))
            if button.icon.SetAlpha then button.icon:SetAlpha(1) end
            button:SetHidden(not isManageTab)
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
        if self.appearanceButton then self.appearanceButton:SetAlpha(alpha) end
    end
    UI.customOpacityWrapperInstalled = true
    UI:ApplyOpacity()
end

local function getSelectedCustomMechanicId(UI, trialKey)
    if trialKey == NON_TRIALS_KEY then return UI.nonTrialsLastMechanicId end
    return UI.customLastMechanicId
end

local function setSelectedCustomMechanicId(UI, trialKey, mechanicId)
    if trialKey == NON_TRIALS_KEY then
        UI.nonTrialsLastMechanicId = mechanicId
    else
        UI.customLastMechanicId = mechanicId
    end
end

local function createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette)
    local mechanicId = mechanic.id
    local active = getSelectedCustomMechanicId(UI, trialKey) == mechanicId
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
            setSelectedCustomMechanicId(UI, trialKey, mechanicId)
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
        local isSelected = getSelectedCustomMechanicId(UI, trialKey) == mechanicId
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
        setSelectedCustomMechanicId(UI, trialKey, mechanicId)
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
    local isSignalPlayer = assignedName == MISSING or isOffline or isDead
    local signalColor = isSignalPlayer and TP.GetAssignmentSignalColor(palette) or nil
    local assignmentBaseText = TP.FormatPositionAssignmentLabel(
        assignedName, positionName, actualRoleName, requiredRoleName, signalColor)
    local isLocked = assignment.locked == true and assignedName ~= MISSING
    local display = TP.FormatAssignmentStatusText(
        assignmentBaseText, isOffline, isDead, isLocked, signalColor,
        palette and palette.lockedText)

    local labelPoolKey = poolKeyOverride
        or (largeText and "customAssignmentPositionLabel" or "customOrganizerPositionLabel")
    local labelParent = parentOverride or UI.container
    local label = UI:AcquireListControl(labelParent, CT_LABEL, labelPoolKey)
    label.tpAssignmentPlayerName = assignedName ~= MISSING and assignedName or nil
    label.tpAssignmentUnitTag = assignedName ~= MISSING and unitTag or nil
    label.tpAssignmentBaseText = assignmentBaseText
    label.tpAssignmentPositionName = positionName
    label.tpAssignmentActualRoleLabel = actualRoleName
    label.tpAssignmentRequiredRoleLabel = requiredRoleName
    label.tpAssignmentIsOffline = isOffline == true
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
                TP.NotifyWarning("TP-GROUP-002")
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

local function appendCustomAssignmentsSection(UI, trialKey, startY, showEmpty, inline)
    local mechanics = TP.GetCustomMechanics(trialKey)
    local visibleCount = #mechanics
    if visibleCount == 0 and not showEmpty then return startY, 0 end

    local palette = UI:GetPalette()
    local y = startY

    if inline then
        -- Keep the explanation below the clear-all button in the heading row.
        y = y + 6
        local description = UI:AcquireListControl(UI.container, CT_LABEL, "nonTrialsDescription")
        description:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y)
        description:SetDimensions(244, 34)
        description.tpPanelWidthMode = "innerLabel"
        description:SetFont(customThemedFont("MEDIUM_FONT", 12))
        description:SetText("Use this area for custom non-Trial assignments\nlike dungeons and achievements.")
        description:SetColor(unpack(palette.text))
        description:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
        table.insert(UI.buttons, description)
        y = y + 38
    end

    if not inline then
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
    end

    if visibleCount == 0 then
        local empty = UI:AcquireListControl(UI.container, CT_LABEL, "customListEmptyState")
        empty:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y)
        empty:SetDimensions(244, 22)
        empty:SetFont(customThemedFont("MEDIUM_FONT", 14))
        empty:SetText(inline and "No assignments yet." or "No custom assignments for this trial.")
        empty:SetColor(unpack(palette.text))
        table.insert(UI.buttons, empty)
        y = y + 26
    end

    for _, mechanic in ipairs(mechanics) do
        local mechanicId = mechanic.id
        local row = createAssignmentMechanicRow(UI, trialKey, mechanic, y, palette)
        table.insert(UI.buttons, row)
        y = y + 34

        if getSelectedCustomMechanicId(UI, trialKey) == mechanicId then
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
        hideChildWindow(existingPicker)
        return
    end

    local entries = getExportableAssignments()

    local picker = TP.CustomExportPicker
    if not picker then
        picker = TP.UI:CreateChildWindow("TrialPositionsCustomExportPicker")
        TP.CustomExportPicker = picker
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(picker) end
    end
    picker.sourceAnchor = anchor
    prepareStandardChildWindow(picker, "EXPORT CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(picker)
    showChildWindow(picker)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        picker, "TrialPositionsCustomExportScrollViewport", CHILD_WINDOW_MARGIN, CHILD_WINDOW_LIST_TOP,
        CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_LIST_HEIGHT)
    if not scrollOk then
        hideChildWindow(picker)
        TP.NotifyError("TP-CUSTOM-002")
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
    local instructionText = #entries > 0
        and "Use the left checkboxes to select assignments. Click a row to preview its exported positions and roles."
        or "Create or import a custom assignment first. It will appear here when available."
    local instruction = createLabel(picker, instructionText,
        CHILD_WINDOW_MARGIN, 44, CHILD_WINDOW_CONTENT_WIDTH, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "exportPickerInstruction")
    table.insert(picker.controls, instruction)

    local selectionLabel = createLabel(picker, "", 18, 70, 350, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "exportPickerSelectionLabel")
    picker.selectionLabel = selectionLabel
    table.insert(picker.controls, selectionLabel)
    local transferLimits = TP.TPA_TRANSFER_LIMITS or {
        maxChars = 28000, estimatedAssignmentsMin = 90, estimatedAssignmentsMax = 150,
    }
    local exportLimitInfo = createLabel(picker,
        "Max. " .. formatTransferNumber(transferLimits.maxChars) .. " characters per export · approx. "
            .. tostring(transferLimits.estimatedAssignmentsMin) .. "–"
            .. tostring(transferLimits.estimatedAssignmentsMax) .. " typical assignments",
        CHILD_WINDOW_MARGIN, 88, CHILD_WINDOW_CONTENT_WIDTH, 16,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "exportPickerLimitInfo")
    table.insert(picker.controls, exportLimitInfo)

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
        local count = countSelected()
        if picker.exportSelectedButton then
            setCustomButtonEnabled(picker.exportSelectedButton, count > 0, palette)
        end
        if picker.clearButton then setCustomButtonEnabled(picker.clearButton, count > 0, palette) end
        if picker.selectAllButton then
            setCustomButtonEnabled(picker.selectAllButton, #picker.entries > count, palette)
        end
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
        if #picker.entries == 0 then
            local empty = createLabel(picker.scrollChild,
                "No custom assignments to export yet. Create one or import an assignment first.",
                12, 12, CHILD_WINDOW_CONTENT_WIDTH - 24, 36, "ZoFontGameSmall", palette.text, nil,
                TP.UI, "exportPickerEmptyState")
            empty.tpScrollAnchorKey = "export-empty"
            empty.tpScrollAnchorY = 12
            empty.tpScrollAnchorHeight = 36
            table.insert(picker.rowControls, empty)
            y = 58
        else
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
        end

        picker.contentHeight = math.max(CHILD_WINDOW_LIST_HEIGHT, y + 4)
        picker.scrollChild:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, picker.contentHeight)
        ZO_Scroll_UpdateScrollBar(picker.scrollViewport, true)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(picker.scrollViewport, picker.scrollArea)
        end
        updateSelectionUI()
        restoreScrollState(scrollState)
    end

    local selectAll, clearSelection = createSelectionToolbarButtons(picker, function()
        for _, entry in ipairs(picker.entries) do picker.selected[entry.selectionKey] = true end
        updateSelectionUI()
    end, function()
        picker.selected = {}
        updateSelectionUI()
    end, TP.UI, "exportPickerSelectAllButton", "exportPickerClearButton")
    picker.selectAllButton = selectAll
    picker.clearButton = clearSelection
    local exportSelected = createButton(picker, "Export selected", 426, CHILD_WINDOW_FOOTER_Y, 110, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedItems = {}
        for _, entry in ipairs(picker.entries) do
            if picker.selected[entry.selectionKey] then table.insert(selectedItems, entry) end
        end
        if #selectedItems == 0 then
            TP.NotifyWarning(nil, "Select at least one custom assignment to export.")
            return
        end
        local code, exportError = TP.ExportSelectedCustomMechanics(selectedItems)
        if not code then
            TP.NotifyTransferIssue(exportError or "EXPORT_INTERNAL")
            return
        end
        openTransferWindow("export", code, nil)
        hideChildWindow(picker)
    end, TP.UI, "exportPickerExportButton")
    picker.exportSelectedButton = exportSelected
    local close = createButton(picker, "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideChildWindow(picker)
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
        hideChildWindow(existingBin)
        return
    end
    if not ensureTables() then return end

    local bin = TP.CustomAssignmentBinWindow
    if not bin then
        bin = TP.UI:CreateChildWindow("TrialPositionsCustomAssignmentBin")
        TP.CustomAssignmentBinWindow = bin
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(bin) end
    end

    prepareStandardChildWindow(bin, "DELETED CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(bin)
    showChildWindow(bin)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        bin, "TrialPositionsCustomBinScrollViewport", CHILD_WINDOW_MARGIN, CHILD_WINDOW_LIST_TOP,
        CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_LIST_HEIGHT)
    if not scrollOk then
        hideChildWindow(bin)
        TP.NotifyError("TP-CUSTOM-003")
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
        CHILD_WINDOW_MARGIN, 44, CHILD_WINDOW_CONTENT_WIDTH, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "binInstructionLabel")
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
        if bin.selectAllButton then setCustomButtonEnabled(bin.selectAllButton, #trash > count, palette) end
        if bin.clearButton then setCustomButtonEnabled(bin.clearButton, count > 0, palette) end
        if bin.restoreSelectedButton then setCustomButtonEnabled(bin.restoreSelectedButton, count > 0, palette) end
        if bin.deleteSelectedButton then setCustomButtonEnabled(bin.deleteSelectedButton, count > 0, palette) end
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
                    group.label = group.label or "Unknown group"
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

        bin.contentHeight = math.max(CHILD_WINDOW_LIST_HEIGHT, y + 4)
        bin.scrollChild:SetDimensions(CHILD_WINDOW_CONTENT_WIDTH, bin.contentHeight)
        ZO_Scroll_UpdateScrollBar(bin.scrollViewport, true)
        if TP.UI.HideScrollDecorationsFor then
            TP.UI:HideScrollDecorationsFor(bin.scrollViewport, bin.scrollArea)
        end
        updateSelectionUI()
        restoreScrollState(scrollState)
    end

    local selectAll, clearSelection = createSelectionToolbarButtons(bin, function()
        disarmDelete()
        bin.selected = {}
        for _, entry in ipairs(getTrash()) do bin.selected[entry] = true end
        updateSelectionUI()
    end, function()
        disarmDelete()
        bin.selected = {}
        updateSelectionUI()
    end, TP.UI, "binSelectAllButton", "binClearButton")
    bin.selectAllButton = selectAll
    bin.clearButton = clearSelection

    local restoreSelected = createButton(bin, "Restore selected", 276, CHILD_WINDOW_FOOTER_Y, 126, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedCount = countSelected()
        if selectedCount == 0 then
            TP.NotifyWarning(nil, "Select at least one Bin entry to restore.")
            return
        end
        local state = captureScrollState()
        local restored, failed, savedDataError = 0, 0, false
        -- Process newest to oldest, matching Restore All's established ordering.
        -- Successful entries are removed at the current index, so the next row
        -- naturally shifts into the same index.
        local index = 1
        while index <= #getTrash() do
            local entryRef = getTrash()[index]
            if bin.selected[entryRef] then
                local ok, reason = TP.RestoreCustomAssignmentFromTrash(index)
                if ok then
                    restored = restored + 1
                else
                    failed = failed + 1
                    if reason == "SAVED_DATA_NOT_READY" or reason == "TRASH_ENTRY_DAMAGED"
                        or reason == "TRASH_INVALID_POSITIONS" then
                        savedDataError = true
                    end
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
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if restored > 0 then
                local restoredVerb = restored == 1 and " was" or " were"
                TP.NotifyInfo(formatCount(restored, "assignment", "assignments") .. restoredVerb
                    .. " restored. Other entries remain in the Bin.")
            end
        elseif failed > 0 then
            local restoredVerb = restored == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(restored, "assignment", "assignments") .. restoredVerb
                .. " restored. " .. tostring(failed) .. " could not be restored and remain in the Bin. "
                .. "If the original group is missing, recreate it and try again.")
        elseif restored > 0 then
            TP.NotifySuccess(formatCount(restored, "assignment", "assignments") .. " restored from the Bin.")
        else
            TP.NotifyWarning(nil, "No assignments could be restored. The Bin entries were kept.")
        end
        renderRows(state)
    end, TP.UI, "binRestoreSelectedButton")
    bin.restoreSelectedButton = restoreSelected

    local deleteSelected
    deleteSelected = createButton(bin, "Delete selected", 412, CHILD_WINDOW_FOOTER_Y, 122, CHILD_WINDOW_FOOTER_HEIGHT, function()
        local selectedCount = countSelected()
        if selectedCount == 0 then
            TP.NotifyWarning(nil, "Select at least one Bin entry to delete.")
            return
        end
        if not bin.deleteSelectedArmed then
            bin.deleteSelectedArmed = true
            deleteSelected.label:SetText("Confirm (" .. tostring(selectedCount) .. ")")
            return
        end
        local state = captureScrollState()
        local deleted, failed, savedDataError = 0, 0, false
        -- Delete from the bottom upward so remaining array indices stay valid.
        local trash = getTrash()
        for index = #trash, 1, -1 do
            local entryRef = trash[index]
            if bin.selected[entryRef] then
                local ok, reason = TP.DeleteCustomAssignmentTrashEntry(index)
                if ok then
                    deleted = deleted + 1
                else
                    failed = failed + 1
                    if reason == "SAVED_DATA_NOT_READY" then savedDataError = true end
                end
            end
        end
        bin.selected = {}
        bin.expandedEntry = nil
        disarmDelete()
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if deleted > 0 then
                local deletedVerb = deleted == 1 and " was" or " were"
                local summary = formatCount(deleted, "assignment", "assignments") .. deletedVerb
                    .. " permanently deleted from the Bin."
                if failed > 0 then
                    summary = summary .. " Other entries could not be deleted and remain in the Bin."
                end
                TP.NotifyInfo(summary)
            end
        elseif failed > 0 then
            local deletedVerb = deleted == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(deleted, "assignment", "assignments") .. deletedVerb
                .. " permanently deleted. " .. tostring(failed) .. " could not be deleted and remain in the Bin. "
                .. "Refresh the Bin and try again.")
        elseif deleted > 0 then
            TP.NotifySuccess(formatCount(deleted, "assignment", "assignments") .. " permanently deleted from the Bin.")
        else
            TP.NotifyWarning(nil, "No Bin entries could be deleted. Refresh the Bin and try again.")
        end
        renderRows(state)
    end, TP.UI, "binDeleteSelectedButton")
    bin.deleteSelectedButton = deleteSelected

    local close = createButton(bin, "Close", 544, CHILD_WINDOW_FOOTER_Y, 78, CHILD_WINDOW_FOOTER_HEIGHT, function()
        hideChildWindow(bin)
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
        hideChildWindow(existingManager)
        return
    end
    if not ensureTables() then return end

    local entries = getExportableAssignments()
    local manager = TP.CustomAssignmentManagerWindow
    if not manager then
        manager = TP.UI:CreateChildWindow("TrialPositionsCustomAssignmentManager")
        TP.CustomAssignmentManagerWindow = manager
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(manager) end
    end

    prepareStandardChildWindow(manager, "ORGANIZE CUSTOM ASSIGNMENTS")
    applySavedWindowOpacity(manager)

    local scrollOk, scrollError = ensureDialogScrollContainer(
        manager, "TrialPositionsCustomManagerScrollViewport", CHILD_WINDOW_MARGIN, CHILD_WINDOW_LIST_TOP,
        CHILD_WINDOW_CONTENT_WIDTH, CHILD_WINDOW_LIST_HEIGHT)
    if not scrollOk then
        TP.NotifyError("TP-CUSTOM-004")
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
            "Reorder within each group using ↑ / ↓. Checkboxes are only for multi-delete.",
            CHILD_WINDOW_MARGIN, 44, CHILD_WINDOW_CONTENT_WIDTH, 24, "ZoFontGameSmall", palette.text, nil, TP.UI, "customOrganizerInstruction")
        manager.selectionLabel = createLabel(manager, "", 18, 74, 340, 20,
            "ZoFontGameSmall", palette.section, nil, TP.UI, "customOrganizerSelectionLabel")
        manager.selectAllButton, manager.clearButton = createSelectionToolbarButtons(manager,
            function() end, function() end,
            TP.UI, "customOrganizerSelectAllButton", "customOrganizerClearButton")
        manager.deleteButton = createButton(manager, "Move selected to Bin", 360, CHILD_WINDOW_FOOTER_Y, 168, CHILD_WINDOW_FOOTER_HEIGHT, function() end,
            TP.UI, "customOrganizerDeleteButton")
        manager.closeButton = createButton(manager, "Close", 536, CHILD_WINDOW_FOOTER_Y, 86, CHILD_WINDOW_FOOTER_HEIGHT, function() end,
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
        setCustomButtonEnabled(manager.selectAllButton, #manager.entries > count)
        setCustomButtonEnabled(manager.clearButton, count > 0)
        setCustomButtonEnabled(manager.deleteButton, count > 0)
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
        -- No global list is ever reordered, so a row cannot cross assignment groups.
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
            TP.NotifyWarning(nil, "Select at least one custom assignment to move to the Bin.")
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
        local moved, failed, savedDataError = 0, 0, false
        -- Delete in reverse display order because each removal is inserted at
        -- the front of the newest-first Bin. Its visible order stays predictable.
        for index = #selectedEntries, 1, -1 do
            local entry = selectedEntries[index]
            local ok, reason = TP.DeleteCustomAssignmentToTrash(entry.trialKey, entry.mechanic.id)
            if ok then
                moved = moved + 1
            else
                failed = failed + 1
                if reason == "SAVED_DATA_NOT_READY" then savedDataError = true end
            end
        end
        manager.selected = {}
        manager.expandedEntryKey = nil
        disarmDelete()
        refreshEntries(scrollState)
        if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
        local retentionMessage = " The Bin keeps only the 20 most recent entries; older entries are discarded."
        if savedDataError then
            TP.NotifyError("TP-DATA-003")
            if moved > 0 then
                local movedVerb = moved == 1 and " was" or " were"
                local summary = formatCount(moved, "custom assignment", "custom assignments") .. movedVerb
                    .. " moved to the Bin."
                if failed > 0 then
                    summary = summary .. " Other assignments could not be moved."
                end
                TP.NotifyInfo(summary .. retentionMessage)
            end
        elseif failed > 0 then
            local movedVerb = moved == 1 and " was" or " were"
            TP.NotifyWarning(nil, formatCount(moved, "custom assignment", "custom assignments") .. movedVerb
                .. " moved to the Bin. " .. tostring(failed) .. " could not be moved. "
                .. "Refresh the list and try again." .. retentionMessage)
        elseif moved > 0 then
            TP.NotifySuccess(formatCount(moved, "custom assignment", "custom assignments")
                .. " moved to the Bin." .. retentionMessage)
        else
            TP.NotifyWarning(nil, "No custom assignments could be moved to the Bin. Refresh the list and try again.")
        end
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
        local contentWidth = CHILD_WINDOW_CONTENT_WIDTH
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
                                        local code, exportError = TP.ExportCustomMechanics(rowTrialKey, mechanicId)
                                        if code then
                                            openTransferWindow("export", code, rowTrialKey)
                                        else
                                            TP.NotifyTransferIssue(exportError or "EXPORT_INTERNAL")
                                        end
                                    end},
                                    {separator = true},
                                    {label = "Delete custom assignment", tone = "danger", callback = function()
                                        local state = captureScrollState()
                                        local ok, reason = TP.DeleteCustomAssignmentToTrash(rowTrialKey, mechanicId)
                                        if not ok then
                                            if reason == "SAVED_DATA_NOT_READY" then
                                                TP.NotifyError("TP-DATA-003")
                                            else
                                                TP.NotifyWarning("TP-CUSTOM-005")
                                            end
                                            return
                                        end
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
                    setCustomButtonEnabled(upButton, rowIndex > 1, palette)
                    upButton.tpScrollAnchorKey = "organize-up:" .. entryKey
                    upButton.tpScrollAnchorY = y
                    upButton.tpScrollAnchorHeight = 28
                    table.insert(manager.rowControls, upButton)

                    local downButton = createButton(manager.scrollChild, "↓", 530, y, 36, 28,
                        function() moveEntry({trialKey = rowTrialKey, mechanic = mechanicRef}, "down") end,
                        TP.UI, "customOrganizerMoveDown")
                    setCustomButtonEnabled(downButton, rowIndex < #mechanics, palette)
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

        manager.contentHeight = math.max(CHILD_WINDOW_LIST_HEIGHT, y + 8)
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
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT and upInside then hideChildWindow(manager) end
    end)
    manager:SetHandler("OnHide", function()
        disarmDelete()
        if TP.UI and TP.UI.HideThemedMenuForParent then
            TP.UI:HideThemedMenuForParent(manager)
        end
    end)

    showChildWindow(manager)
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
    local layout = CREATE_PANEL_LAYOUT
    local y = 0

    -- Match the Assignments tab: keep the same top inset, but do not draw
    -- the extra horizontal rule above the MANAGE heading. The outer panel
    -- frame already provides the necessary separation.
    y = y + layout.topInset

    local heading = UI:AcquireListControl(UI.container, CT_LABEL, "customCreateHeading")
    heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    heading:SetDimensions(150, layout.headingHeight)
    heading:SetFont(customPlainFont("ZoFontGame"))
    heading:SetText("MANAGE")
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + layout.headingHeight + layout.headingGap

    local createRowY = y
    local createAssignmentButton = createButton(UI.container, "+ Create Custom", 0, createRowY, 1, layout.buttonHeight, function()
        openMechanicEditor(nil, nil)
    end, UI, "customCreateAssignmentButton")
    table.insert(UI.buttons, createAssignmentButton)

    local organizeButton = createButton(UI.container, "Organize", 0, createRowY, 1, layout.buttonHeight, function()
        showCustomAssignmentManager()
    end, UI, "customCreateOrganizeButton")
    table.insert(UI.buttons, organizeButton)

    y = createRowY + layout.buttonHeight + layout.rowGap
    local actionRowY = y

    local importButton = createButton(UI.container, "Import", 0, actionRowY, 1, layout.buttonHeight, function()
        openTransferWindow("import", "", nil, true)
    end, UI, "customCreateImportButton")
    local exportButton
    exportButton = createButton(UI.container, "Export", 0, actionRowY, 1, layout.buttonHeight, function()
        showExportTrialMenu(exportButton)
    end, UI, "customCreateExportButton")
    local binButton = createButton(UI.container, "Bin", 0, actionRowY, 1, layout.buttonHeight, function()
        showCustomAssignmentBin()
    end, UI, "customCreateBinButton")
    table.insert(UI.buttons, importButton)
    table.insert(UI.buttons, exportButton)
    table.insert(UI.buttons, binButton)

    UI.panelGridRows = {
        {
            controls = { createAssignmentButton, organizeButton },
            weights = { 1, 1 },
            y = createRowY,
        },
        {
            controls = { importButton, exportButton, binButton },
            weights = { 1, 1, 1 },
            y = actionRowY,
        },
    }

    y = actionRowY + layout.buttonHeight + layout.bottomPadding
    UI.contentHeight = y
    UI.container:SetDimensions(304, UI.contentHeight)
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
            -- The custom view creates its controls outside the base renderer.
            -- Reapply the current camera-mode mouse state after the complete
            -- tree has been rebuilt, not just before these controls exist.
            if self.UpdatePanelMouseInteractionForUIMode then
                self:UpdatePanelMouseInteractionForUIMode()
            end
            if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
            return result
        end

        local selectedZoneId = self:GetSelectedZoneId()
        local selectedKey = self.myAssignmentsTrialKey
        if selectedKey ~= NON_TRIALS_KEY then
            selectedKey = selectedZoneId and TP.GetCustomTrialKeyForZone(selectedZoneId) or selectedKey
        end
        if not selectedKey or not TP.GetCustomTrialName(selectedKey) then
            selectedKey = TP.GetCustomTrialKeyForZone(TP.GetAlphabeticalFirstTrialZoneId())
        end
        self.myAssignmentsTrialKey = selectedKey
        if TP.SV then TP.SV.myAssignmentsTrialKey = selectedKey end

        local scrollOffset = self:BeginMyAssignmentsRefresh(selectedKey)
        local result = originalPopulate(self, ...)
        addAssignmentTabs(self)
        self:UpdateCustomTabAppearance()
        self.window:SetDimensions(280, self.window:GetHeight() + 26)

        if selectedKey then
            local startY = self.container:GetHeight() - 40
            local isNonTrials = selectedKey == NON_TRIALS_KEY
            local finalY = appendCustomAssignmentsSection(
                self, selectedKey, startY, isNonTrials, isNonTrials)
            local extraHeight = math.max(0, finalY - startY + 10)
            if extraHeight > 0 then
                self.container:SetDimensions(304, self.container:GetHeight() + extraHeight)
                self.window:SetDimensions(280, self.window:GetHeight() + extraHeight)
            end
            self.contentHeight = self.container:GetHeight()
        end
        self:ApplyAdaptivePanelWidth()
        self:EndMyAssignmentsRefresh(scrollOffset)
        -- The base renderer applies mouse transparency before the custom
        -- assignment section and tabs are appended. A group refresh can rebuild
        -- this view while the panel remains visible in camera-control mode, so
        -- synchronize once more after every generated control is present.
        if self.UpdatePanelMouseInteractionForUIMode then
            self:UpdatePanelMouseInteractionForUIMode()
        end
        if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
        return result
    end

    local originalSetSelectedTrial = UI.SetSelectedTrial
    UI.SetSelectedTrial = function(self, selection, isManual)
        if selection == NON_TRIALS_KEY then
            self:HideTrialDropdown()
            self.zoneSelectionSource = "manual"
            self.myAssignmentsTrialKey = NON_TRIALS_KEY
            if TP.SV then TP.SV.myAssignmentsTrialKey = NON_TRIALS_KEY end
            self.customLastMechanicId = nil
            TP.lastMechanicShown = nil
            if self.window and not self.window:IsHidden() then
                self:PopulateMechanicList()
            end
            if TP.UpdateGroupEventSubscriptions then TP.UpdateGroupEventSubscriptions() end
            return true
        end

        local zoneId = tonumber(selection)
        if not TP.IsSupportedTrialZone(zoneId) then return end
        self.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(zoneId)
        if TP.SV then TP.SV.myAssignmentsTrialKey = self.myAssignmentsTrialKey end
        self.customLastMechanicId = nil
        return originalSetSelectedTrial(self, zoneId, isManual)
    end

    local originalShouldExpandMechanic = UI.ShouldExpandMechanic
    UI.ShouldExpandMechanic = function(self, mechanicName, savedZone)
        if self.activeTab == "builtIn"
            and getSelectedCustomMechanicId(self, self.myAssignmentsTrialKey) then
            return false
        end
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

    function UI:HideCustomAssignmentTransientPopups()
        if TP.CustomMechanicEditor then
            hideAssignmentTrialMenu(TP.CustomMechanicEditor)
        end
    end

    function UI:CloseCustomAssignmentChildWindows()
        self:HideAllChildWindows()
    end

    UI.customWrapperInstalled = true
    addAssignmentTabs(UI)
    installTabOpacity(UI)
end

function TP.InitializeCustomAssignments()
    if not ensureTables() then return end
    if not TP.UI then return end
    migrateLegacyCustomTrials()
    -- Edit boxes retain keyboard focus across an Alt-Tab or Windows-key focus
    -- change on some ESO UI paths. Release only TrialPositions-owned edit boxes
    -- so the game and add-on keybindings receive input again when focus returns.
    EVENT_MANAGER:RegisterForEvent("TrialPositions_CustomWindowFocus", EVENT_GAME_FOCUS_CHANGED,
        function(_, hasFocus)
            if hasFocus or not TP.UI then return end
            for window in pairs(TP.UI.childWindows or {}) do
                TP.UI:ReleaseChildWindowFocus(window)
            end
            TP.UI:HideTransientPopups()
        end)
    -- Retire the obsolete custom-trial selector field from older SavedVariables.
    TP.SV.customSelectedTrialKey = nil
    local selectedZoneId = TP.UI:GetSelectedZoneId()
    local currentTrialZoneId = TP.GetCurrentPlayerTrialZoneId()
    local savedMainTrialKey = TP.SV.myAssignmentsTrialKey
    local savedMainTrialKind, savedMainTrialZoneId = splitTrialKey(savedMainTrialKey)
    if currentTrialZoneId and TP.GetTrialData(currentTrialZoneId) then
        -- The actual supported Trial always wins during startup inside a Trial.
        TP.UI.selectedZoneId = currentTrialZoneId
        TP.UI.zoneSelectionSource = "zone"
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(currentTrialZoneId)
    elseif savedMainTrialKey == NON_TRIALS_KEY then
        -- Keep an explicit Non-Trials selection while outside supported Trials.
        TP.UI.myAssignmentsTrialKey = NON_TRIALS_KEY
        TP.UI.customLastMechanicId = nil
        TP.UI.zoneSelectionSource = "manual"
    elseif savedMainTrialKind == "zone" and TP.GetTrialData(savedMainTrialZoneId) then
        -- Restore the last selected/visited supported Trial before falling back
        -- to the alphabetic first entry. GetSelectedZoneId() above may have
        -- initialized that fallback, so the valid SavedVariables key wins here.
        TP.UI.selectedZoneId = savedMainTrialZoneId
        TP.UI.zoneSelectionSource = "zone"
        TP.UI.myAssignmentsTrialKey = savedMainTrialKey
    elseif selectedZoneId and TP.GetTrialData(selectedZoneId) then
        TP.UI.myAssignmentsTrialKey = TP.GetCustomTrialKeyForZone(selectedZoneId)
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
        -- Background role refreshes are scoped to the one custom assignment
        -- selected in the shared TRIALS view, including the Non-Trials profile.
        if TP.UI.activeTab ~= "builtIn" then return false end
        local trialKey = TP.UI.myAssignmentsTrialKey
        local selectedMechanicId = getSelectedCustomMechanicId(TP.UI, trialKey)
        local mechanicId = requestedMechanicId or selectedMechanicId
        if not mechanicId or not trialKey then return false end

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
