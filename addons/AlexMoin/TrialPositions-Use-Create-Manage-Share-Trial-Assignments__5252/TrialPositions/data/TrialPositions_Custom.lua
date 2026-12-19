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

local function ensureTables()
    if type(TP.SV) ~= "table" then return false end
    if type(TP.SV.customTrials) ~= "table" then TP.SV.customTrials = {} end
    if type(TP.SV.customMechanics) ~= "table" then TP.SV.customMechanics = {} end
    if type(TP.SV.customAssignments) ~= "table" then TP.SV.customAssignments = {} end
    if type(TP.SV.customAssignmentTrash) ~= "table" then TP.SV.customAssignmentTrash = {} end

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

    -- The Bin is intentionally limited to the five most recently deleted
    -- custom assignments. Trim old/corrupt over-cap data during normal access.
    while #TP.SV.customAssignmentTrash > 5 do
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
                            if assignment.override ~= nil and type(assignment.override) ~= "boolean" then
                                assignment.override = false
                            end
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
    TP.SV.nextCustomMechanicId = math.max(1, math.floor(tonumber(TP.SV.nextCustomMechanicId) or 1))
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
        if saved[index].override == nil then saved[index].override = false end
    end
    for index = #saved, #(mechanic.positions or {}) + 1, -1 do saved[index] = nil end

    TP.SV.customAssignments[trialKey][mechanic.id] = saved
    return saved
end

local function getGroupPlayers()
    -- Share the group snapshot with built-in assignment logic. Players without
    -- a supported selected role are not eligible for role-restricted slots.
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

local function getCurrentZoneId()
    local index = GetUnitZoneIndex("player")
    if not index then return nil end
    return tonumber(GetZoneId(index))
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

-- Move a complete custom assignment into the persistent five-item Bin.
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
    while #TP.SV.customAssignmentTrash > 5 do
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

function TP.RestoreCustomAssignmentFromTrash(index)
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
    return true, mechanic.title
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
        local ok = TP.RestoreCustomAssignmentFromTrash(index)
        if ok then
            restored = restored + 1 -- The next Bin item shifts into this index.
        else
            kept = kept + 1
            index = index + 1
        end
    end
    return restored, kept
end

function TP.AssignCustomMechanic(trialKey, mechanicId, silent, shuffle)
    if not ensureTables() then return nil end
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return nil end

    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local players = getGroupPlayers()
    if GetGroupSize() == 0 then
        -- Match the stable built-in behavior: keep saved assignments when the
        -- group disbands and leave the complete custom template visible.
        saveCustomAssignments(trialKey, mechanicId, assignments)
        TP.lastCustomMechanicShown = mechanicId
        return TP.FormatPositions(assignments)
    end
    local byName = {}
    for _, player in ipairs(players) do byName[player.name] = player end

    local order = {}
    for index, position in ipairs(mechanic.positions) do table.insert(order, index) end
    table.sort(order, function(left, right)
        local leftPriority = rolePriority(mechanic.positions[left].role)
        local rightPriority = rolePriority(mechanic.positions[right].role)
        if leftPriority == rightPriority then return left < right end
        return leftPriority < rightPriority
    end)

    local used = {}
    for _, slotIndex in ipairs(order) do
        local definition = mechanic.positions[slotIndex]
        local assignment = assignments[slotIndex]
        local current = assignment.name
        local player = current and byName[current] or nil
        local valid = player and roleMatches(definition.role, player.role) and not used[current]

        if shuffle and not assignment.override then valid = false end
        if not valid then
            assignment.name = MISSING
            assignment.assignedRole = nil
            assignment.override = false
            player = nil
        end

        if assignment.name ~= MISSING and player then
            used[player.name] = true
        else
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
                    assignment.override = false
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

    saveCustomAssignments(trialKey, mechanicId, assignments)
    TP.lastCustomMechanicShown = mechanicId

    local message = TP.FormatPositions(assignments)
    if not silent and TP.UI then TP.UI:PopulateMechanicList() end
    return message
end

function TP.OverrideCustomAssignment(trialKey, mechanicId, positionIndex, playerName)
    local mechanic = findMechanic(trialKey, mechanicId)
    local definition = mechanic and mechanic.positions[positionIndex]
    if not definition then return false end

    local normalizedName = TP.NormalizeName(playerName)
    local players = getGroupPlayers()
    local candidate
    for _, player in ipairs(players) do
        if player.name == normalizedName then candidate = player break end
    end
    if not candidate or not roleMatches(definition.role, candidate.role) then
        TP.msg("That player does not match the required role for this position.")
        return false
    end

    local assignments = ensureAssignmentTable(trialKey, mechanic)
    for index, assignment in ipairs(assignments) do
        if index ~= positionIndex and assignment.name == normalizedName then
            assignment.name = MISSING
            assignment.assignedRole = nil
            assignment.override = false
        end
    end
    assignments[positionIndex].name = normalizedName
    assignments[positionIndex].position = definition.name
    assignments[positionIndex].role = definition.role -- required slot role
    assignments[positionIndex].assignedRole = candidate.role
    assignments[positionIndex].override = true
    saveCustomAssignments(trialKey, mechanicId, assignments)

    if TP.UI then TP.UI:PopulateMechanicList() end
    TP.PrintCustomAssignments(trialKey, mechanicId)
    return true
end

function TP.ClearCustomAssignment(trialKey, mechanicId, positionIndex)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local slot = assignments[positionIndex]
    if not slot then return end
    slot.name = MISSING
    slot.assignedRole = nil
    slot.override = false
    saveCustomAssignments(trialKey, mechanicId, assignments)
    if TP.UI then TP.UI:PopulateMechanicList() end
end

function TP.SetCustomAssignmentLock(trialKey, mechanicId, positionIndex, locked)
    local mechanic = findMechanic(trialKey, mechanicId)
    if not mechanic then return end
    local assignments = ensureAssignmentTable(trialKey, mechanic)
    local assignment = assignments[positionIndex]
    if not assignment or assignment.name == MISSING then return end
    assignment.override = locked and true or false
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
    local currentZoneId = UI and UI.GetSelectedZoneId and UI:GetSelectedZoneId() or getCurrentZoneId()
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
        if not assignment then assignment = { name = MISSING, override = false } end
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
    if not editor then
        editor = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomMechanicEditor")
        applyWindowPalette(editor, "CUSTOM ASSIGNMENT")
        TP.CustomMechanicEditor = editor
        if UI.RegisterScalableMenu then UI:RegisterScalableMenu(editor) end
    end
    hideAssignmentTrialMenu(editor)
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
        for _, mechanicKey in ipairs(TP.GetMechanicOrder(zoneId) or {}) do
            local definition = TP.GetMechanicDefinition(zoneId, mechanicKey)
            if definition and type(definition.positions) == "table" then
                local sourceKey = mechanicKey
                local sourceDefinition = definition
                table.insert(entries, {
                    label = "Built-in: " .. tostring(sourceKey),
                    callback = function()
                        local copied = getTemplatePositions(sourceDefinition.positions,
                            sourceDefinition.assignment and sourceDefinition.assignment.roleSlots)
                        if #copied == 0 then TP.msg("This template has no positions.") return end
                        if #copied > 12 then TP.msg("This template has more than 12 positions and cannot be copied.") return end
                        editor.positionValues = copied
                        if editor.rebuildRows then editor.rebuildRows(true) end
                    end,
                })
            end
        end

        for _, mechanic in ipairs(TP.GetCustomMechanics(editor.trialKey)) do
            if mechanic and type(mechanic.positions) == "table" then
                local sourceMechanic = mechanic
                table.insert(entries, {
                    label = "Custom: " .. tostring(sourceMechanic.title or "Untitled"),
                    callback = function()
                        local copied = getTemplatePositions(sourceMechanic.positions)
                        if #copied == 0 then TP.msg("This template has no positions.") return end
                        if #copied > 12 then TP.msg("This template has more than 12 positions and cannot be copied.") return end
                        editor.positionValues = copied
                        if editor.rebuildRows then editor.rebuildRows(true) end
                    end,
                })
            end
        end

        if #entries == 0 then
            TP.msg("No saved templates are available for this trial.")
            return
        end
        UI:ShowThemedMenu(anchor, entries, {width = 260})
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
                UI:ShowThemedMenu(roleButton, roleEntries, {width = 150})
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

local function customExportChecksum(value)
    local checksum = 0
    for index = 1, #value do
        checksum = (checksum * 31 + string.byte(value, index)) % 2147483647
    end
    return string.format("%08X", checksum)
end

local function appendMechanicExport(lines, mechanic)
    local positions = mechanic.positions or {}
    table.insert(lines, string.format("MECH|%s|%d", hexEncode(mechanic.title), #positions))
    for _, position in ipairs(positions) do
        table.insert(lines, "POS|" .. hexEncode(position.name) .. "|" .. normalizeRequiredRole(position.role))
    end
end

local function serializeMechanics(trialKey, onlyMechanicId)
    local trialName = TP.GetCustomTrialName(trialKey)
    if not trialName then return nil end
    local kind, value = splitTrialKey(trialKey)
    if kind ~= "zone" then return nil end

    local lines = {
        "TPCA2",
        "TRIAL|builtin|" .. tostring(value) .. "|" .. hexEncode(trialName),
    }
    local included = 0
    for _, mechanic in ipairs(TP.GetCustomMechanics(trialKey)) do
        if not onlyMechanicId or mechanic.id == onlyMechanicId then
            appendMechanicExport(lines, mechanic)
            included = included + 1
        end
    end
    if included == 0 then return nil end
    local payload = table.concat(lines, "\n")
    return payload .. "\nCHECK|" .. customExportChecksum(payload)
end

local function serializeSelectedMechanics(selectedItems)
    if type(selectedItems) ~= "table" or #selectedItems == 0 then
        return nil, "Select at least one custom assignment to export."
    end

    local lines = {"TPCA3", "BUNDLE|1"}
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
            table.insert(lines, "TRIAL|builtin|" .. tostring(group.zoneId) .. "|" .. hexEncode(group.name))
            for _, mechanic in ipairs(group.mechanics) do
                appendMechanicExport(lines, mechanic)
                included = included + 1
            end
        end
    end
    if included == 0 then return nil, "There are no valid assignments selected for export." end

    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK|" .. customExportChecksum(payload)
    if #code > 50000 then
        return nil, "This selection is too large for one export code. Select fewer assignments and export them in multiple batches."
    end
    return code
end

TP.ExportCustomMechanics = serializeMechanics
TP.ExportSelectedCustomMechanics = serializeSelectedMechanics

local function parseMechanicEntries(lines, index, sourceKind, stopAtTrial)
    local imported = {}
    while index <= #lines and not (stopAtTrial and (lines[index] or ""):match("^TRIAL|")) do
        local titleHex, bossHex, countText
        if sourceKind == "legacy" then
            titleHex, bossHex, countText = (lines[index] or ""):match("^MECH|([^|]*)|([^|]*)|(%d+)$")
        else
            titleHex, countText = (lines[index] or ""):match("^MECH|([^|]*)|(%d+)$")
        end
        if not titleHex then
            return nil, index, "The export code contains an invalid mechanic entry."
        end
        local title = hexDecode(titleHex)
        local boss = sourceKind == "legacy" and hexDecode(bossHex) or ""
        local count = tonumber(countText)
        if not title or #title > 64 or (sourceKind == "legacy" and not boss)
            or TP.TrimText(title, 64) == "" or not count or count < 1 or count > 12 then
            return nil, index, "The export code contains invalid mechanic data."
        end
        index = index + 1

        local mechanic = {title = TP.TrimText(title, 64), positions = {}}
        for _ = 1, count do
            local positionHex, role = (lines[index] or ""):match("^POS|([^|]*)|(%w+)$")
            local positionName = hexDecode(positionHex)
            if not positionName or #positionName > 48 or TP.TrimText(positionName, 48) == "" then
                return nil, index, "The export code contains an invalid position or role."
            end
            table.insert(mechanic.positions, {
                name = TP.TrimText(positionName, 48),
                role = normalizeRequiredRole(role),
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
    if sourceKind ~= "builtin" and sourceKind ~= "custom" and sourceKind ~= "legacy" then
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
    if type(text) ~= "string" or TP.TrimText(text, 50001) == "" then
        return nil, "Paste a Trial Positions export code first."
    end
    if #text > 50000 then
        return nil, "The export code is too large. Check that the complete code was copied."
    end

    local lines = {}
    for line in text:gmatch("[^\r\n]+") do
        if line ~= "" then table.insert(lines, line) end
    end
    local format = lines[1]
    if format ~= "TPCA1" and format ~= "TPCA2" and format ~= "TPCA3" then
        return nil, "This is not a valid Trial Positions custom export."
    end
    if format == "TPCA2" or format == "TPCA3" then
        local suppliedChecksum = (lines[#lines] or ""):match("^CHECK|([%x]+)$")
        if not suppliedChecksum then
            return nil, "The export is incomplete or has no checksum. Copy the full export code again."
        end
        table.remove(lines)
        local payload = table.concat(lines, "\n")
        if string.upper(suppliedChecksum) ~= customExportChecksum(payload) then
            return nil, "The export code failed its integrity check. It may have been cut off or changed while copying. Nothing was imported."
        end
    end

    if format == "TPCA3" then
        if lines[2] ~= "BUNDLE|1" then
            return nil, "The multi-assignment export has an unsupported bundle version."
        end
        local trials, seenZones = {}, {}
        local index, totalMechanics = 3, 0
        while index <= #lines do
            local parsedKind, sourceZoneText, trialNameHex = (lines[index] or ""):match("^TRIAL|([%a]+)|([^|]*)|([^|]*)$")
            if not parsedKind then return nil, "The multi-export contains an invalid trial section." end
            local identity, identityError = validateTrialIdentity(parsedKind, sourceZoneText, trialNameHex)
            if not identity then return nil, identityError end
            if identity.kind ~= "builtin" then
                return nil, "Multi-export currently supports built-in trials only. Nothing was imported."
            end
            if seenZones[identity.zoneId] then
                return nil, "The multi-export contains the same trial more than once. Nothing was imported."
            end
            seenZones[identity.zoneId] = true
            index = index + 1
            local mechanics, nextIndex, mechanicError = parseMechanicEntries(lines, index, "builtin", true)
            if not mechanics then return nil, mechanicError end
            identity.mechanics = mechanics
            index = nextIndex
            totalMechanics = totalMechanics + #mechanics
            if totalMechanics > 500 then return nil, "The multi-export contains too many assignments." end
            table.insert(trials, identity)
            if #trials > 30 then return nil, "The multi-export contains too many trial sections." end
        end
        if #trials == 0 then return nil, "The multi-export does not contain any trial sections." end
        return {format = format, trials = trials}
    end

    local sourceKind, trialNameHex, sourceZoneText, index
    if format == "TPCA2" then
        local parsedKind
        parsedKind, sourceZoneText, trialNameHex = (lines[2] or ""):match("^TRIAL|([%a]+)|([^|]*)|([^|]*)$")
        sourceKind = parsedKind
        index = 3
    else
        -- Backwards compatibility with legacy pre-stable custom-assignment exports.
        trialNameHex, sourceZoneText = (lines[2] or ""):match("^TRIAL|([^|]*)|([^|]*)$")
        sourceKind = "legacy"
        index = 3
    end
    local identity, identityError = validateTrialIdentity(sourceKind, sourceZoneText, trialNameHex)
    if not identity then return nil, identityError end
    local mechanics, _, mechanicError = parseMechanicEntries(lines, index, sourceKind, false)
    if not mechanics then return nil, mechanicError end
    identity.mechanics = mechanics
    return {format = format, trials = {identity}}
end

local function findMatchingImportTrial(source)
    if source.kind == "custom" then
        return nil, nil, "unsupported_custom_trial"
    end

    if source.zoneId and TP.GetTrialData(source.zoneId) then
        local key = "zone:" .. tostring(source.zoneId)
        return key, TP.GetCustomTrialName(key)
    end

    -- TPCA1 exports did not contain an explicit trial type. For those older
    -- files, allow an exact built-in trial-name match when no Zone ID exists.
    if source.kind == "legacy" and not source.zoneId then
        local normalizedName = string.lower(TP.TrimText(source.name, 64))
        for _, item in ipairs(TP.GetSortedTrialZones and TP.GetSortedTrialZones() or {}) do
            if string.lower(TP.TrimText(item.name, 64)) == normalizedName then
                local key = "zone:" .. tostring(item.zoneId)
                return key, TP.GetCustomTrialName(key)
            end
        end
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

local function openTransferWindow(mode, exportText, trialKey)
    local transfer = TP.CustomTransferWindow
    if not transfer then
        transfer = WINDOW_MANAGER:CreateTopLevelWindow("TrialPositionsCustomTransferWindow")
        applyWindowPalette(transfer, "CUSTOM ASSIGNMENTS TRANSFER", 600, 490)
        TP.CustomTransferWindow = transfer
        if TP.UI and TP.UI.RegisterScalableMenu then TP.UI:RegisterScalableMenu(transfer) end
    end
    for _, control in ipairs(transfer.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    transfer.controls = {}
    TP.UI:BeginListControlReuse()
    transfer:SetDimensions(600, 490)
    applySavedWindowOpacity(transfer)
    transfer:SetHidden(false)
    local palette = TP.UI:GetPalette()
    local instruction = mode == "export"
        and "Share this code. It contains only the assignments you selected, their trial identities, positions and roles — not player names."
        or "Paste a TPCA1, TPCA2 or multi-trial TPCA3 code. Every trial is matched by its Zone ID; the complete import succeeds or nothing is imported."
    local instructionLabel = createLabel(transfer, instruction, 18, 48, 560, 34,
        "ZoFontGameSmall", palette.text, nil, TP.UI, "transferInstructionLabel")
    table.insert(transfer.controls, instructionLabel)

    local edit = TP.UI:AcquireListControl(transfer, CT_EDITBOX, "transferEditBox")
    edit:SetAnchor(TOPLEFT, transfer, TOPLEFT, 18, 88)
    edit:SetDimensions(564, 290)
    edit:SetFont(customPlainFont("ZoFontGame"))
    edit:SetMaxInputChars(50000)
    edit:SetMultiLine(true)
    if edit.SetNewLineEnabled then edit:SetNewLineEnabled(true) end
    edit:SetMouseEnabled(true)
    edit:SetKeyboardEnabled(true)
    edit:SetEditEnabled(true)
    if edit.SetCopyEnabled then edit:SetCopyEnabled(true) end
    edit:SetColor(unpack(palette.text))
    edit:SetText(exportText or "")
    edit:SetHandler("OnMouseDown", function(control)
        if control.TakeFocus then control:TakeFocus() end
    end)
    transfer.edit = edit
    table.insert(transfer.controls, edit)

    if mode == "export" then
        local closeButton = createButton(transfer, "Close", 492, 408, 90, 32, function()
            transfer:SetHidden(true)
        end, TP.UI, "transferCloseButton")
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

        local importMatchingButton = createButton(transfer, "Import", 250, 408, 100, 32, function()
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
        local cancelButton = createButton(transfer, "Cancel", 510, 448, 72, 28, function()
            transfer:SetHidden(true)
        end, TP.UI, "transferCancelButton")
        table.insert(transfer.controls, importMatchingButton)
        table.insert(transfer.controls, cancelButton)
    end
end

local function createRow(parent, text, y, palette, active, width, callback, poolUI, poolKey)
    local button = poolUI and poolUI:AcquireListControl(parent, CT_BUTTON, poolKey)
        or WINDOW_MANAGER:CreateControl(nil, parent, CT_BUTTON)
    button:SetDimensions(width or 260, 26)
    if width and width >= 240 then button.tpPanelWidthMode = "full" end
    button:SetAnchor(TOPLEFT, parent, TOPLEFT, 0, y)
    button:SetMouseEnabled(true)
    if button.SetClickSound then button:SetClickSound("Click") end

    local bg = button.rowBg
    if not bg then
        bg = WINDOW_MANAGER:CreateControl(nil, button, CT_BACKDROP)
        bg:SetAnchorFill(button)
        button.rowBg = bg
    end
    bg:SetCenterColor(unpack(active and palette.activeRow or palette.row))
    bg:SetEdgeColor(unpack(active and palette.activeEdge or palette.rowEdge))
    bg:SetEdgeTexture(nil, 1, 1, 1)

    local label = button.label
    if not label then
        label = WINDOW_MANAGER:CreateControl(nil, button, CT_LABEL)
        button.label = label
    end
    if label.ClearAnchors then label:ClearAnchors() end
    label:SetAnchor(TOPLEFT, button, TOPLEFT, 12, 0)
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, 0)
    label:SetFont(customPlainFont("ZoFontWinH4"))
    label:SetText(text)
    label:SetColor(unpack(active and palette.activeText or palette.text))
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)
    button:SetHandler("OnMouseEnter", function(self)
        self.rowBg:SetCenterColor(unpack(palette.hoverRow))
        self.rowBg:SetEdgeColor(unpack(palette.hoverEdge))
        self.label:SetColor(unpack(palette.hoverText))
    end)
    button:SetHandler("OnMouseExit", function(self)
        self.rowBg:SetCenterColor(unpack(active and palette.activeRow or palette.row))
        self.rowBg:SetEdgeColor(unpack(active and palette.activeEdge or palette.rowEdge))
        self.label:SetColor(unpack(active and palette.activeText or palette.text))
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
            bgColor, edgeColor, textColor = palette.activeRow, palette.activeEdge, palette.activeText
        else
            bgColor, edgeColor, textColor = palette.row, palette.rowEdge, palette.text
        end
        button.bg:SetCenterColor(unpack(bgColor))
        button.bg:SetEdgeColor(unpack(edgeColor))
        button.text:SetColor(unpack(textColor))
        -- Both tabs always use the same explicit font face and point size.
        -- BOLD_FONT maps to clean MEDIUM_FONT in Light/Pink-light via this helper.
        button.text:SetFont(customThemedFont("BOLD_FONT", 13))
    end

    local function addTab(label, tab, x, width)
        local button = WINDOW_MANAGER:CreateControl(nil, UI.window, CT_BUTTON)
        button:SetDimensions(width, 24)
        button:SetAnchor(TOPLEFT, UI.window, TOPLEFT, x, 40)
        button:SetMouseEnabled(true)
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
            UI.activeTab = tab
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
    label:SetAnchor(BOTTOMRIGHT, button, BOTTOMRIGHT, -6, 0)
    label:SetFont(customThemedFont("BOLD_FONT", 15))
    label:SetText("•  " .. title)
    label:SetColor(unpack(active and palette.activeText or palette.text))
    label:SetHorizontalAlignment(TEXT_ALIGN_LEFT)
    label:SetVerticalAlignment(TEXT_ALIGN_CENTER)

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

    button:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if not upInside then return end
        if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            local message = TP.AssignCustomMechanic(trialKey, mechanicId, true, false)
            UI.customLastMechanicId = mechanicId
            UI:PopulateMechanicList()
            if message then TP.StartChatMessage(message, CHAT_CHANNEL_PARTY) end
        elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
            UI:ShowThemedMenu(control, {
                {label = "Edit custom assignment", callback = function()
                    openMechanicEditor(trialKey, findMechanic(trialKey, mechanicId))
                end},
                {label = "Shuffle all", callback = function()
                    local message = TP.AssignCustomMechanic(trialKey, mechanicId, true, true)
                    UI.customLastMechanicId = mechanicId
                    UI:PopulateMechanicList()
                    if message then TP.StartChatMessage(message, CHAT_CHANNEL_PARTY) end
                end},
                {label = "Clear assignments", tone = "warning", callback = function()
                    TP.SV.customAssignments[trialKey] = TP.SV.customAssignments[trialKey] or {}
                    TP.SV.customAssignments[trialKey][mechanicId] = nil
                    UI:PopulateMechanicList()
                end},
                -- MY ASSIGNMENTS is intentionally a safe-use area: users can
                -- edit and manage active assignments, but destructive deletion
                -- and export actions are kept in CREATE NEW.
            })
        end
    end)
    return button
end

local function createCustomAssignmentPositionLabel(UI, trialKey, mechanic, slotIndex, assignment, y, palette, largeText, readOnly)
    local mechanicId = mechanic.id
    local definition = mechanic.positions[slotIndex]
    local assignedName = assignment.name or MISSING
    local requiredRoleName = ROLE_LABELS[normalizeRequiredRole(definition.role)]
    local positionName = definition.name
    local actualRole = assignedName ~= MISSING and TP.GetActualRoleKey(assignedName, assignment.assignedRole) or nil
    if actualRole then assignment.assignedRole = actualRole end
    local actualRoleName = actualRole and TP.GetRoleLabel(actualRole) or nil
    local unitTag = assignedName ~= MISSING and TP.GetUnitTagByName(assignedName) or nil
    local isOffline = unitTag and IsUnitOnline and not IsUnitOnline(unitTag)
    local display = TP.FormatPositionAssignmentLabel(
        assignedName, positionName, actualRoleName, requiredRoleName)
    if isOffline then display = display .. " (offline)" end
    if assignment.override and assignedName ~= MISSING then display = display .. " (locked)" end

    local labelPoolKey = largeText and "customAssignmentPositionLabel" or "customOverviewPositionLabel"
    local label = UI:AcquireListControl(UI.container, CT_LABEL, labelPoolKey)
    label:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 25, y)
    label:SetFont(customThemedFont("MEDIUM_FONT", largeText and 14 or 12))
    -- Use the same adaptive, tooltip-backed row treatment as built-in trials.
    local rowHeight = largeText and 21 or 18
    local desiredWidth = TP.ConfigureAssignmentRowLabel(label, display, 232, rowHeight)
    UI:RegisterAdaptiveAssignmentLabel(label, desiredWidth, rowHeight)
    local baseColor = assignedName == MISSING and palette.missingText
        or (isOffline and palette.offlineText or palette.playerText)
    label:SetColor(unpack(baseColor))
    label:SetMouseEnabled(true)
    -- CREATE NEW is an overview only: its position labels are deliberately
    -- read-only. MY ASSIGNMENTS continues to use the interactive handlers.
    if not readOnly then
        label:SetHandler("OnMouseUp", function(control, mouseButton, upInside)
        if not upInside then return end
        if assignedName == MISSING then
            if mouseButton ~= MOUSE_BUTTON_INDEX_LEFT and mouseButton ~= MOUSE_BUTTON_INDEX_RIGHT then return end
            local used = {}
            local entries = {}
            local assignments = ensureAssignmentTable(trialKey, mechanic)
            for index, item in ipairs(assignments) do
                if index ~= slotIndex and item.name ~= MISSING then used[item.name] = true end
            end
            for _, player in ipairs(getGroupPlayers()) do
                if not used[player.name] and roleMatches(definition.role, player.role) then
                    local candidateName = player.name
                    table.insert(entries, {
                        label = candidateName,
                        callback = function()
                            TP.OverrideCustomAssignment(trialKey, mechanicId, slotIndex, candidateName)
                        end,
                    })
                end
            end
            UI:ShowPlayerAssignmentDropdown(control, "Assign " .. positionName .. " (" .. requiredRoleName .. ")", entries)
        elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
            UI:ShowThemedMenu(control, {
                {label = assignment.override and "Unlock position" or "Lock position",
                    tone = assignment.override and "success" or "warning", callback = function()
                        TP.SetCustomAssignmentLock(trialKey, mechanicId, slotIndex, not assignment.override)
                    end},
                {label = "Remove this assignment", tone = "danger", callback = function()
                    TP.ClearCustomAssignment(trialKey, mechanicId, slotIndex)
                end},
                {label = "Whisper player", callback = function()
                    local currentUnitTag = TP.GetUnitTagByName(assignedName)
                    if currentUnitTag then StartChatInput(string.format("/w %s %s", assignedName, TP.FormatPositions({{name = assignedName, position = positionName}})))
                    else TP.msg(string.format("Whisper not sent: %s is not currently in your group.", assignedName)) end
                end},
            })
        elseif mouseButton == MOUSE_BUTTON_INDEX_LEFT then
            local currentUnitTag = TP.GetUnitTagByName(assignedName)
            if currentUnitTag then
                StartChatInput(string.format("/w %s %s", assignedName, TP.FormatPositions({{name = assignedName, position = positionName}})))
            else
                TP.msg(string.format("Whisper not sent: %s is not currently in your group.", assignedName))
            end
        end
        end)
    else
        -- A pooled label may previously have represented an interactive row.
        -- Clear that handler so CREATE NEW previews remain strictly read-only.
        label:SetHandler("OnMouseUp", nil)
    end
    label:SetHandler("OnMouseEnter", function(control)
        control:SetColor(unpack(palette.hoverText))
        TP.ShowAssignmentRowTooltip(control)
    end)
    label:SetHandler("OnMouseExit", function(control)
        control:SetColor(unpack(baseColor))
        TP.HideAssignmentRowTooltip()
    end)
    return label
end

local function appendCustomAssignmentsSection(UI, trialKey, startY, showEmpty)
    local mechanics = TP.GetCustomMechanics(trialKey)
    if #mechanics == 0 and not showEmpty then return startY, 0 end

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

    if #mechanics == 0 then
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

local function showExportTrialMenu(anchor)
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
    applySavedWindowOpacity(picker)
    picker:SetHidden(false)
    for _, control in ipairs(picker.rowControls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    picker.entries = entries
    -- Each export session starts empty so a previous selection cannot be
    -- accidentally included in a later export.
    picker.selected = {}
    picker.page = 1
    picker.pageSize = 12
    picker.controls = picker.controls or {}
    picker:SetClampedToScreen(true)
    picker:ClearAnchors()
    picker:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)

    local palette = TP.UI:GetPalette()
    TP.UI:BeginListControlReuse()
    for _, control in ipairs(picker.controls) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    picker.controls = {}

    local instruction = createLabel(picker,
        "Select exactly which assignments to include. The export can contain assignments from multiple trials.",
        18, 44, 604, 26, "ZoFontGameSmall", palette.text, nil, TP.UI, "exportPickerInstruction")
    table.insert(picker.controls, instruction)

    local selectionLabel = createLabel(picker, "", 18, 70, 604, 20,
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

    local function renderPage()
        for _, control in ipairs(picker.rowControls or {}) do
            if control and control.SetHidden then control:SetHidden(true) end
        end
        picker.rowControls = {}
        TP.UI:BeginListControlReuse()
        local firstIndex = (picker.page - 1) * picker.pageSize + 1
        local lastIndex = math.min(#picker.entries, firstIndex + picker.pageSize - 1)
        local y = 96
        for index = firstIndex, lastIndex do
            local entry = picker.entries[index]
            local selected = picker.selected[entry.selectionKey] == true
            local prefix = selected and "[x] " or "[ ] "
            local label = prefix .. entry.trialName .. "  -  " .. (entry.mechanic.title or "Untitled")
            local row = createRow(picker, label, y, palette, selected, 604, function()
                picker.selected[entry.selectionKey] = not picker.selected[entry.selectionKey]
                renderPage()
            end, TP.UI, "exportPickerRow")
            row.label:SetFont(customPlainFont("ZoFontGame"))
            table.insert(picker.rowControls, row)
            y = y + 26
        end
        local pageCount = math.max(1, math.ceil(#picker.entries / picker.pageSize))
        selectionLabel:SetText(tostring(countSelected()) .. " selected  |  " .. tostring(#picker.entries) .. " available")
        picker.pageLabel:SetText("Page " .. tostring(picker.page) .. " / " .. tostring(pageCount))
        picker.prevButton:SetAlpha(picker.page > 1 and 1 or 0.45)
        picker.nextButton:SetAlpha(picker.page < pageCount and 1 or 0.45)
    end

    local selectAll = createButton(picker, "Select all", 18, 434, 88, 30, function()
        for _, entry in ipairs(picker.entries) do picker.selected[entry.selectionKey] = true end
        renderPage()
    end, TP.UI, "exportPickerSelectAllButton")
    local clearSelection = createButton(picker, "Clear", 112, 434, 72, 30, function()
        picker.selected = {}
        renderPage()
    end, TP.UI, "exportPickerClearButton")
    picker.prevButton = createButton(picker, "<", 190, 434, 42, 30, function()
        if picker.page > 1 then picker.page = picker.page - 1 renderPage() end
    end, TP.UI, "exportPickerPreviousButton")
    picker.pageLabel = createLabel(picker, "", 238, 434, 92, 30,
        "ZoFontGameSmall", palette.text, TEXT_ALIGN_CENTER, TP.UI, "exportPickerPageLabel")
    picker.nextButton = createButton(picker, ">", 334, 434, 42, 30, function()
        local pageCount = math.max(1, math.ceil(#picker.entries / picker.pageSize))
        if picker.page < pageCount then picker.page = picker.page + 1 renderPage() end
    end, TP.UI, "exportPickerNextButton")
    local exportSelected = createButton(picker, "Export selected", 386, 434, 150, 30, function()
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
    local cancel = createButton(picker, "Cancel", 544, 434, 78, 30, function()
        picker:SetHidden(true)
    end, TP.UI, "exportPickerCancelButton")

    for _, control in ipairs({selectAll, clearSelection, picker.prevButton, picker.pageLabel,
        picker.nextButton, exportSelected, cancel}) do
        table.insert(picker.controls, control)
    end
    renderPage()
end

local function appendCreateAssignmentsForTrial(UI, trialKey, trialName, startY, palette)
    local mechanics = TP.GetCustomMechanics(trialKey)
    if #mechanics == 0 then return startY end

    local wm = WINDOW_MANAGER
    local y = startY
    local divider = UI:AcquireListControl(UI.container, CT_TEXTURE, "customCreateDivider")
    divider:SetDimensions(260, 1)
    divider.tpPanelWidthMode = "divider"
    divider:SetColor(unpack(palette.divider))
    divider:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    divider:SetTexture("EsoUI/Art/Miscellaneous/horizontalDivider.dds")
    table.insert(UI.buttons, divider)
    y = y + 8

    local heading = UI:AcquireListControl(UI.container, CT_LABEL, "customCreateTrialHeading")
    heading:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 0, y)
    heading:SetDimensions(260, 20)
    heading.tpPanelWidthMode = "full"
    heading:SetFont(customThemedFont("MEDIUM_FONT", 12))
    heading:SetText(trialName)
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + 23

    for _, mechanic in ipairs(mechanics) do
        local mechanicId = mechanic.id
        -- CREATE NEW is a cross-trial overview, not an assignment surface.
        -- Left-click only expands/collapses the saved position preview.
        local isActive = UI.customOverviewMechanicId == mechanicId
        local title = mechanic.title or "Untitled"
        local row = createRow(UI.container, "•  " .. title, y, palette, isActive, 260,
            function(control, mouseButton)
                if mouseButton == MOUSE_BUTTON_INDEX_LEFT then
                    if UI.customOverviewMechanicId == mechanicId then
                        UI.customOverviewMechanicId = nil
                    else
                        UI.customOverviewMechanicId = mechanicId
                    end
                    UI:PopulateMechanicList()
                elseif mouseButton == MOUSE_BUTTON_INDEX_RIGHT then
                    UI:ShowThemedMenu(control, {
                        {label = "Edit custom assignment", callback = function()
                            openMechanicEditor(trialKey, findMechanic(trialKey, mechanicId))
                        end},
                        {label = "Export this mechanic", callback = function()
                            local code = serializeMechanics(trialKey, mechanicId)
                            if code then openTransferWindow("export", code, trialKey) end
                        end},
                        {separator = true},
                        {label = "Delete custom assignment", tone = "danger", callback = function()
                            local ok, err = TP.DeleteCustomAssignmentToTrash(trialKey, mechanicId)
                            if not ok then TP.msg(err or "The assignment could not be moved to the Bin.") return end
                            if UI.customOverviewMechanicId == mechanicId then UI.customOverviewMechanicId = nil end
                            UI:PopulateMechanicList()
                            TP.msg("Custom assignment moved to the Bin.")
                        end},
                    })
                end
            end, UI, "customOverviewMechanicRow")
        table.insert(UI.buttons, row)
        y = y + 29

        if isActive then
            local assignments = ensureAssignmentTable(trialKey, mechanic)
            for slotIndex, assignment in ipairs(assignments) do
                local label = createCustomAssignmentPositionLabel(
                    UI, trialKey, mechanic, slotIndex, assignment, y, palette, false, true
                )
                table.insert(UI.buttons, label)
                y = y + 18
            end
            y = y + 6
        end
    end
    return y
end

local function showCustomAssignmentBin()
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
    applySavedWindowOpacity(bin)
    bin:SetHidden(false)

    for _, control in ipairs(bin.controls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    for _, control in ipairs(bin.rowControls or {}) do
        if control and control.SetHidden then control:SetHidden(true) end
    end
    bin.controls = {}
    bin.rowControls = {}
    TP.UI:BeginListControlReuse()

    local palette = TP.UI:GetPalette()
    local instruction = createLabel(bin,
        "The Bin keeps the five most recently deleted custom assignments. Restore them or remove them permanently.",
        18, 44, 604, 34, "ZoFontGameSmall", palette.text, nil, TP.UI, "binInstructionLabel")
    table.insert(bin.controls, instruction)

    local status = createLabel(bin, "", 18, 78, 604, 20,
        "ZoFontGameSmall", palette.section, nil, TP.UI, "binStatusLabel")
    table.insert(bin.controls, status)

    local function renderRows()
        bin.deleteAllArmed = false
        if bin.deleteAllButton and bin.deleteAllButton.label then
            bin.deleteAllButton.label:SetText("Delete all")
        end
        for _, control in ipairs(bin.rowControls or {}) do
            if control and control.SetHidden then control:SetHidden(true) end
        end
        bin.rowControls = {}
        TP.UI:BeginListControlReuse()

        local trash = TP.SV.customAssignmentTrash or {}
        status:SetText(tostring(#trash) .. " / 5 deleted assignments")
        if #trash == 0 then
            local empty = createLabel(bin, "The Bin is empty.", 24, 126, 590, 36,
                "ZoFontGame", palette.text, nil, TP.UI, "binEmptyState")
            table.insert(bin.rowControls, empty)
            return
        end

        for index, entry in ipairs(trash) do
            local entryIndex = index
            local y = 104 + ((entryIndex - 1) * 62)
            local bg = TP.UI:AcquireListControl(bin, CT_BACKDROP, "binRowBackground")
            bg:SetAnchor(TOPLEFT, bin, TOPLEFT, 18, y)
            bg:SetDimensions(604, 54)
            bg:SetCenterColor(unpack(palette.row))
            bg:SetEdgeColor(unpack(palette.rowEdge))
            bg:SetEdgeTexture(nil, 1, 1, 1)

            local title = type(entry) == "table" and entry.mechanic and entry.mechanic.title
                or "Damaged assignment"
            local trialName = type(entry) == "table" and TP.GetCustomTrialName(entry.trialKey)
                or nil
            local titleLabel = createLabel(bin, tostring(title), 28, y + 3, 384, 23,
                customThemedFont("BOLD_FONT", 13), palette.text, nil, TP.UI, "binTitleLabel")
            local trialLabel = createLabel(bin, tostring(trialName or "Unknown trial"),
                28, y + 27, 384, 20, "ZoFontGameSmall", palette.section, nil, TP.UI, "binTrialLabel")

            local restoreButton = createButton(bin, "Restore", 426, y + 12, 82, 30, function()
                local ok, result = TP.RestoreCustomAssignmentFromTrash(entryIndex)
                if ok then
                    TP.msg("Restored custom assignment: " .. tostring(result) .. ".")
                    if TP.UI and TP.UI.PopulateMechanicList then TP.UI:PopulateMechanicList() end
                else
                    TP.msg(result or "The assignment could not be restored.")
                end
                renderRows()
            end, TP.UI, "binRestoreButton")
            local deleteButton = createButton(bin, "Delete", 516, y + 12, 90, 30, function()
                if TP.DeleteCustomAssignmentTrashEntry(entryIndex) then
                    TP.msg("Custom assignment permanently deleted.")
                end
                renderRows()
            end, TP.UI, "binDeleteButton")

            for _, control in ipairs({bg, titleLabel, trialLabel, restoreButton, deleteButton}) do
                table.insert(bin.rowControls, control)
            end
        end
    end

    local restoreAll = createButton(bin, "Restore all", 18, 434, 120, 30, function()
        local restored, kept = TP.RestoreAllCustomAssignmentsFromTrash()
        if restored > 0 and TP.UI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        TP.msg(tostring(restored) .. " assignment(s) restored."
            .. (kept > 0 and (" " .. tostring(kept) .. " could not be restored and remain in the Bin.") or ""))
        bin.deleteAllArmed = false
        renderRows()
    end, TP.UI, "binRestoreAllButton")
    local deleteAll
    deleteAll = createButton(bin, "Delete all", 148, 434, 120, 30, function()
        if not bin.deleteAllArmed then
            bin.deleteAllArmed = true
            deleteAll.label:SetText("Confirm delete all")
            return
        end
        TP.ClearCustomAssignmentTrash()
        bin.deleteAllArmed = false
        TP.msg("The Bin was emptied permanently.")
        renderRows()
    end, TP.UI, "binDeleteAllButton")
    bin.deleteAllButton = deleteAll
    local close = createButton(bin, "Close", 530, 434, 76, 30, function()
        bin:SetHidden(true)
        bin.deleteAllArmed = false
    end, TP.UI, "binCloseButton")
    for _, control in ipairs({restoreAll, deleteAll, close}) do
        table.insert(bin.controls, control)
    end

    bin:SetHandler("OnHide", function()
        bin.deleteAllArmed = false
    end)
    renderRows()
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
    local wm = WINDOW_MANAGER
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
    heading:SetDimensions(200, 20)
    heading:SetFont(customPlainFont("ZoFontGame"))
    heading:SetText("CREATE NEW")
    heading:SetColor(unpack(palette.section))
    table.insert(UI.buttons, heading)
    y = y + 24

    local createAssignmentButton = createButton(UI.container, "+ Create Custom Assignment", 0, y, 260, 26, function()
        openMechanicEditor(nil, nil)
    end, UI, "customCreateAssignmentButton")
    table.insert(UI.buttons, createAssignmentButton)
    y = y + 34

    local importButton = createButton(UI.container, "Import", 0, y, 100, 22, function()
        openTransferWindow("import", "", nil)
    end, UI, "customCreateImportButton")
    local exportButton
    exportButton = createButton(UI.container, "Export", 108, y, 100, 22, function()
        showExportTrialMenu(exportButton)
    end, UI, "customCreateExportButton")
    local binButton = createButton(UI.container, "Bin", 216, y, 44, 22, function()
        showCustomAssignmentBin()
    end, UI, "customCreateBinButton")
    table.insert(UI.buttons, importButton)
    table.insert(UI.buttons, exportButton)
    table.insert(UI.buttons, binButton)
    y = y + 30

    local anyMechanics = false
    for _, option in ipairs(getAssignmentTrialOptions()) do
        local mechanics = TP.GetCustomMechanics(option.key)
        if #mechanics > 0 then
            anyMechanics = true
            y = appendCreateAssignmentsForTrial(UI, option.key, option.label, y, palette)
            y = y + 3
        end
    end

    if not anyMechanics then
        local empty = UI:AcquireListControl(UI.container, CT_LABEL, "customCreateEmptyState")
        empty:SetAnchor(TOPLEFT, UI.container, TOPLEFT, 8, y + 8)
        empty:SetDimensions(244, 36)
        empty.tpPanelWidthMode = "innerLabel"
        empty:SetFont(customThemedFont("MEDIUM_FONT", 12))
        empty:SetText("No custom assignments yet. Create one above.")
        empty:SetColor(unpack(palette.text))
        table.insert(UI.buttons, empty)
        y = y + 48
    end

    UI.contentHeight = y + 10
    UI.container:SetDimensions(260, UI.contentHeight)
    UI.window:SetDimensions(280, y + 84)
    UI:ApplyAdaptivePanelWidth()
end

local function installUI()
    local UI = TP.UI
    if not UI or UI.customWrapperInstalled then return end

    local originalPopulate = UI.PopulateMechanicList
    UI.PopulateMechanicList = function(self, ...)
        if self.activeTab == "custom" then
            return populateCustomMechanicList(self)
        end

        local selectedZoneId = self:GetSelectedZoneId()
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
    TP.RefreshActiveCustomAssignments = function(skipUI)
        if not TP.UI or not TP.UI.customLastMechanicId then return false end
        local mechanicId = TP.UI.customLastMechanicId
        local trialKey = TP.UI.activeTab == "custom"
            and findTrialKeyForMechanic(mechanicId) or TP.UI.myAssignmentsTrialKey
        if not trialKey then return false end
        TP.AssignCustomMechanic(trialKey, mechanicId, true, false)
        if not skipUI and TP.UI.PopulateMechanicList then
            TP.UI:PopulateMechanicList()
        end
        return true
    end
end
