-- TrialPositions_Custom_Transfer.lua

TrialPositions = TrialPositions or {}
local TP = TrialPositions
assert(type(TP.Custom) == "table", "TrialPositions_Custom.lua must load before Custom_Transfer.lua")
local Custom = TP.Custom
assert(type(Custom._NormalizeRequiredRole) == "function", "Custom role normalization dependency is missing")
assert(type(Custom._EnsureTables) == "function", "Custom SavedVariables validator dependency is missing")
assert(type(Custom._CreateMechanicId) == "function", "Custom mechanic ID allocator dependency is missing")
assert(type(TP.TrimText) == "function", "TrialPositions_Utils.lua must load before Custom_Transfer.lua")
assert(type(TP.GetCustomTrialName) == "function", "Custom trial lookup dependency is missing")
assert(type(TP.GetCustomTrialZoneId) == "function", "Custom trial key lookup dependency is missing")
assert(type(TP.GetCustomMechanics) == "function", "Custom mechanic getter dependency is missing")
assert(type(TP.GetTrialData) == "function", "TrialPositions_Data.lua must load before Custom_Transfer.lua")
assert(type(TP.NON_TRIALS_KEY) == "string", "Custom Non-Trials key is missing")
assert(type(TP.NON_TRIALS_LABEL) == "string", "Custom Non-Trials label is missing")
assert(type(TP.NotifyInfo) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifySuccess) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifyWarning) == "function", "TrialPositions notification API is missing")
assert(type(TP.NotifyError) == "function", "TrialPositions notification API is missing")

local normalizeRequiredRole = Custom._NormalizeRequiredRole
local NON_TRIALS_KEY = TP.NON_TRIALS_KEY
local NON_TRIALS_LABEL = TP.NON_TRIALS_LABEL

local TRANSFER_ISSUES = {
    TPA_EMPTY_INPUT = {class = "WARNING", message = "Paste a complete TrialPositions assignment export code first."},
    TPA_WRONG_IMPORT_TYPE = {class = "WARNING", message = "This is an Appearance & Designs export, not an assignment export. Nothing was imported. Open Appearance & Designs and choose Import there."},
    TPA_INVALID_FORMAT = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INCOMPLETE = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_CHECKSUM_FAILED = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_MECHANIC = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_POSITION = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_TRIAL_NAME = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_ZONE_ID = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_MISSING_ZONE_ID = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_INVALID_NONTRIAL_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_DUPLICATE_GROUP = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_EMPTY_BUNDLE = {class = "WARNING", id = "TP-TRANSFER-001"},
    TPA_UNSUPPORTED_VERSION = {class = "WARNING", id = "TP-TRANSFER-002"},
    TPA_UNSUPPORTED_GROUP = {class = "WARNING", id = "TP-TRANSFER-003"},
    TPA_ASSIGNMENT_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    TPA_GROUP_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    IMPORT_SIZE_LIMIT = {class = "WARNING", id = "TP-TRANSFER-007"},
    TPA_UNKNOWN_GROUP = {class = "WARNING", id = "TP-TRANSFER-006"},
    EXPORT_SIZE_LIMIT = {class = "WARNING", id = "TP-TRANSFER-008"},
    EXPORT_INVALID_DATA = {class = "ERROR", id = "TP-DATA-003"},
    EXPORT_INTERNAL = {class = "ERROR", id = "TP-TRANSFER-005"},
    SAVED_DATA_NOT_READY = {class = "ERROR", id = "TP-DATA-003"},
    EXPORT_GROUP_NOT_FOUND = {class = "WARNING", id = "TP-TRANSFER-006"},
    EXPORT_UNSUPPORTED_GROUP = {class = "WARNING", id = "TP-TRANSFER-003"},
    EXPORT_ASSIGNMENT_LIMIT = {class = "WARNING", id = "TP-TRANSFER-008"},
    ASSIGNMENT_CHANGED = {class = "WARNING", id = "TP-ASSIGN-001"},
    EXPORT_EMPTY = {class = "INFO", message = "This group has no custom assignments to export yet."},
    EXPORT_EMPTY_SELECTION = {class = "WARNING", message = "Select at least one custom assignment to export."},
}

function TP.NotifyTransferIssue(reasonCode)
    local issue = TRANSFER_ISSUES[reasonCode]
    assert(issue, "Unmapped TrialPositions transfer reason: " .. tostring(reasonCode))

    if issue.class == "INFO" then
        return TP.NotifyInfo(issue.message)
    elseif issue.class == "WARNING" then
        if issue.id then return TP.NotifyWarning(issue.id) end
        return TP.NotifyWarning(nil, issue.message)
    elseif issue.class == "ERROR" then
        return TP.NotifyError(issue.id)
    end
    assert(false, "Invalid TrialPositions transfer issue class: " .. tostring(issue.class))
end

local TPA_TRANSFER_MAX_CHARS = 28000
local TPA_IMPORT_EDIT_MAX_CHARS = TPA_TRANSFER_MAX_CHARS + 1

local TPA_ESTIMATED_ASSIGNMENTS_MIN = 90
local TPA_ESTIMATED_ASSIGNMENTS_MAX = 150


TP.TPA_TRANSFER_LIMITS = {
    maxChars = TPA_TRANSFER_MAX_CHARS,
    importEditMaxChars = TPA_IMPORT_EDIT_MAX_CHARS,
    estimatedAssignmentsMin = TPA_ESTIMATED_ASSIGNMENTS_MIN,
    estimatedAssignmentsMax = TPA_ESTIMATED_ASSIGNMENTS_MAX,
}

local function encode_byte(char)
    return string.format("%02X", string.byte(char))
end

local function decode_pair(pair)
    return string.char(tonumber(pair, 16))
end

function TP.TransferHexEncode(value)
    return (tostring(value or ""):gsub(".", encode_byte))
end

function TP.TransferHexDecode(value)
    if type(value) ~= "string" or (#value % 2) ~= 0 or value:find("[^%x]") then return nil end
    return (value:gsub("(%x%x)", decode_pair))
end

local hexEncode, hexDecode = TP.TransferHexEncode, TP.TransferHexDecode

function TP.TransferChecksum(value)
    local checksum = 0
    for index = 1, #value do
        checksum = (checksum * 31 + string.byte(value, index)) % 2147483647
    end
    return string.format("%08X", checksum)
end

local TPA_SEPARATOR = ";"

local function appendMechanicExport(lines, mechanic)

    if type(mechanic) ~= "table" or type(mechanic.title) ~= "string" then
        return false, "EXPORT_INVALID_DATA"
    end
    local title = TP.TrimText(mechanic.title, 64)
    local positions = mechanic.positions
    if title == "" or type(positions) ~= "table" or #positions < 1 or #positions > 12 then
        return false, "EXPORT_INVALID_DATA"
    end

    table.insert(lines, "MECH" .. TPA_SEPARATOR .. hexEncode(title) .. TPA_SEPARATOR .. tostring(#positions))
    for index = 1, #positions do
        local position = positions[index]
        if type(position) ~= "table" or type(position.name) ~= "string" then
            return false, "EXPORT_INVALID_DATA"
        end
        local positionName = TP.TrimText(position.name, 48)
        if positionName == "" then
            return false, "EXPORT_INVALID_DATA"
        end
        table.insert(lines, "POS" .. TPA_SEPARATOR .. hexEncode(positionName) .. TPA_SEPARATOR .. normalizeRequiredRole(position.role))
    end
    return true
end

local function resolveExportTrialKey(trialKey)
    if trialKey == NON_TRIALS_KEY then return "nonTrials" end
    local zoneId = TP.GetCustomTrialZoneId(trialKey)
    if zoneId then return "zone", zoneId end
    return nil
end

local function serializeMechanics(trialKey, onlyMechanicId)
    local trialName = TP.GetCustomTrialName(trialKey)
    if not trialName then
        return nil, "EXPORT_GROUP_NOT_FOUND"
    end
    local kind, value = resolveExportTrialKey(trialKey)
    local bundleVersion, groupRecord
    if kind == "zone" then
        bundleVersion = "BUNDLE;1"
        groupRecord = "TRIAL;builtin;" .. tostring(value) .. ";" .. hexEncode(trialName)
    elseif kind == "nonTrials" then
        bundleVersion = "BUNDLE;2"
        groupRecord = "TRIAL;nontrial;;" .. hexEncode(trialName)
    else
        return nil, "EXPORT_UNSUPPORTED_GROUP"
    end

    local lines = {"TPA", bundleVersion, groupRecord}
    local included = 0
    for _, mechanic in ipairs(TP.GetCustomMechanics(trialKey)) do
        if not onlyMechanicId or mechanic.id == onlyMechanicId then
            local appended, appendError = appendMechanicExport(lines, mechanic)
            if not appended then return nil, appendError end
            included = included + 1
            if included > 500 then
                return nil, "EXPORT_ASSIGNMENT_LIMIT"
            end
        end
    end
    if included == 0 then
        if onlyMechanicId then
            return nil, "ASSIGNMENT_CHANGED"
        end
        return nil, "EXPORT_EMPTY"
    end
    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK;" .. TP.TransferChecksum(payload)
    if #code > TPA_TRANSFER_MAX_CHARS then
        return nil, "EXPORT_SIZE_LIMIT"
    end
    return code
end

local function serializeSelectedMechanics(selectedItems)
    if type(selectedItems) ~= "table" or #selectedItems == 0 then
        return nil, "EXPORT_EMPTY_SELECTION"
    end

    local lines = {"TPA"}
    local grouped, groupOrder = {}, {}
    local usesNonTrials = false
    for _, item in ipairs(selectedItems) do
        if type(item) ~= "table" or type(item.trialKey) ~= "string" or type(item.mechanic) ~= "table" then
            return nil, "ASSIGNMENT_CHANGED"
        end
        local kind, zoneId = resolveExportTrialKey(item.trialKey)
        local trialName = TP.GetCustomTrialName(item.trialKey)
        if (kind ~= "zone" and kind ~= "nonTrials") or not trialName then
            return nil, "EXPORT_UNSUPPORTED_GROUP"
        end
        if kind == "nonTrials" then usesNonTrials = true end
        local group = grouped[item.trialKey]
        if not group then
            group = {kind = kind, zoneId = zoneId, name = trialName, mechanics = {}}
            grouped[item.trialKey] = group
            table.insert(groupOrder, item.trialKey)
        end

        local duplicate = false
        for _, current in ipairs(group.mechanics) do
            if current.id and current.id == item.mechanic.id then duplicate = true break end
        end
        if not duplicate then table.insert(group.mechanics, item.mechanic) end
    end

    table.insert(lines, 2, usesNonTrials and "BUNDLE;2" or "BUNDLE;1")
    local included = 0
    for _, trialKey in ipairs(groupOrder) do
        local group = grouped[trialKey]
        if #group.mechanics > 0 then
            if group.kind == "nonTrials" then
                table.insert(lines, "TRIAL;nontrial;;" .. hexEncode(group.name))
            else
                table.insert(lines, "TRIAL;builtin;" .. tostring(group.zoneId) .. ";" .. hexEncode(group.name))
            end
            for _, mechanic in ipairs(group.mechanics) do
                local appended, appendError = appendMechanicExport(lines, mechanic)
                if not appended then return nil, appendError end
                included = included + 1
                if included > 500 then
                    return nil, "EXPORT_ASSIGNMENT_LIMIT"
                end
            end
        end
    end
    if included == 0 then return nil, "EXPORT_EMPTY_SELECTION" end

    local payload = table.concat(lines, "\n")
    local code = payload .. "\nCHECK;" .. TP.TransferChecksum(payload)
    if #code > TPA_TRANSFER_MAX_CHARS then
        return nil, "EXPORT_SIZE_LIMIT"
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
            return nil, index, "TPA_INVALID_MECHANIC"
        end
        local title = hexDecode(titleHex)
        local count = tonumber(countText)
        if not title or #title > 64 or TP.TrimText(title, 64) == "" or not count or count < 1 or count > 12 then
            return nil, index, "TPA_INVALID_MECHANIC"
        end
        index = index + 1

        local mechanic = {title = TP.TrimText(title, 64), positions = {}}
        for _ = 1, count do
            local positionHex, role = (lines[index] or ""):match("^POS;([^;]*);(%w+)$")
            local positionName = hexDecode(positionHex)
            local validRole = role == "tank" or role == "healer" or role == "dps" or role == "any"
            if not positionName or #positionName > 48 or TP.TrimText(positionName, 48) == "" or not validRole then
                return nil, index, "TPA_INVALID_POSITION"
            end
            table.insert(mechanic.positions, {
                name = TP.TrimText(positionName, 48),
                role = role,
            })
            index = index + 1
        end
        table.insert(imported, mechanic)
        if #imported > 500 then
            return nil, index, "TPA_ASSIGNMENT_LIMIT"
        end
    end
    if #imported == 0 then return nil, index, "TPA_EMPTY_BUNDLE" end
    return imported, index
end

local function validateTrialIdentity(sourceKind, sourceZoneText, trialNameHex)
    if sourceKind ~= "builtin" and sourceKind ~= "custom" and sourceKind ~= "nontrial" then
        return nil, "TPA_INVALID_GROUP"
    end
    local sourceTrialName = hexDecode(trialNameHex)
    if not sourceTrialName or #sourceTrialName > 64 or TP.TrimText(sourceTrialName, 64) == "" then
        return nil, "TPA_INVALID_TRIAL_NAME"
    end
    sourceTrialName = TP.TrimText(sourceTrialName, 64)

    local sourceZoneId
    if sourceZoneText and sourceZoneText ~= "" then
        sourceZoneId = tonumber(sourceZoneText)
        if not sourceZoneId or sourceZoneId < 1 or sourceZoneId ~= math.floor(sourceZoneId) then
            return nil, "TPA_INVALID_ZONE_ID"
        end
    end
    if sourceKind == "builtin" and not sourceZoneId then
        return nil, "TPA_MISSING_ZONE_ID"
    end
    if sourceKind == "nontrial" then
        if sourceZoneId or sourceTrialName ~= NON_TRIALS_LABEL then
            return nil, "TPA_INVALID_NONTRIAL_GROUP"
        end
    end
    return {kind = sourceKind, name = sourceTrialName, zoneId = sourceZoneId}
end

local function detectTransferMarker(text)
    local prefix = text:sub(1, 128)
    prefix = prefix:gsub("^\239\187\191", "")
    prefix = prefix:gsub("^%s*```[%w_-]*%s*", "")

    if prefix:match("^%s*TPD[%sB]") then return "TPD" end
    if prefix:match("^%s*TPA[%sB]") then return "TPA" end
    if prefix:match("^%s*TPCA4[%sB]") then return "TPCA4" end
    return nil
end

local function parseCustomExport(text)
    if type(text) ~= "string" then
        return nil, "TPA_EMPTY_INPUT"
    end


    if detectTransferMarker(text) == "TPD" then
        return nil, "TPA_WRONG_IMPORT_TYPE"
    end

    if #text > TPA_TRANSFER_MAX_CHARS then
        return nil, "IMPORT_SIZE_LIMIT"
    end
    if TP.TrimText(text, TPA_TRANSFER_MAX_CHARS + 1) == "" then
        return nil, "TPA_EMPTY_INPUT"
    end

    text = text:gsub("\r\n", "\n"):gsub("\r", "\n")
    text = text:gsub("\194\160", " ")
    text = text:gsub("\226\128\139", "")
    text = text:gsub("^\239\187\191", "")

    text = text:gsub("^%s*```[%w_-]*%s*", "")
    text = text:gsub("%s*```%s*$", "")

    text = text:gsub("^(%s*TPA)(BUNDLE;[12])", "%1\n%2")
    text = text:gsub("^(%s*TPCA4)(BUNDLE;[12])", "%1\n%2")
    text = text:gsub("TRIAL;", "\nTRIAL;")
    text = text:gsub("MECH;", "\nMECH;")
    text = text:gsub("POS;", "\nPOS;")
    text = text:gsub("CHECK;", "\nCHECK;")

    local lines = {}
    for record in text:gmatch("%S+") do
        lines[#lines + 1] = record
    end
    local formatMarker = lines[1]
    if formatMarker == "TPD" then
        return nil, "TPA_WRONG_IMPORT_TYPE"
    end
    if formatMarker ~= "TPA" and formatMarker ~= "TPCA4" then
        return nil, "TPA_INVALID_FORMAT"
    end

    local checkPattern = "^CHECK;([%x]+)$"
    local suppliedChecksum = (lines[#lines] or ""):match(checkPattern)
    if not suppliedChecksum or #suppliedChecksum ~= 8 then
        return nil, "TPA_INCOMPLETE"
    end
    table.remove(lines)
    local payload = table.concat(lines, "\n")
    if string.upper(suppliedChecksum) ~= TP.TransferChecksum(payload) then
        return nil, "TPA_CHECKSUM_FAILED"
    end

    local bundleVersion = lines[2]
    if bundleVersion ~= "BUNDLE;1" and bundleVersion ~= "BUNDLE;2" then
        return nil, "TPA_UNSUPPORTED_VERSION"
    end
    local trials, seenGroups = {}, {}
    local index, totalMechanics = 3, 0
    while index <= #lines do
        local parsedKind, sourceZoneText, trialNameHex = (lines[index] or ""):match("^TRIAL;([%a]+);([^;]*);([^;]*)$")
        if not parsedKind then return nil, "TPA_INVALID_GROUP" end
        local identity, identityError = validateTrialIdentity(parsedKind, sourceZoneText, trialNameHex)
        if not identity then return nil, identityError end
        if identity.kind == "custom" then
            return nil, "TPA_UNSUPPORTED_GROUP"
        end
        if identity.kind == "nontrial" and bundleVersion ~= "BUNDLE;2" then
            return nil, "TPA_UNSUPPORTED_VERSION"
        end
        local groupKey = identity.kind == "nontrial"
            and NON_TRIALS_KEY or ("zone:" .. tostring(identity.zoneId))
        if seenGroups[groupKey] then
            return nil, "TPA_DUPLICATE_GROUP"
        end
        seenGroups[groupKey] = true
        index = index + 1
        local mechanics, nextIndex, mechanicError = parseMechanicEntries(lines, index, true)
        if not mechanics then return nil, mechanicError end
        identity.mechanics = mechanics
        index = nextIndex
        totalMechanics = totalMechanics + #mechanics
        if totalMechanics > 500 then return nil, "TPA_ASSIGNMENT_LIMIT" end
        table.insert(trials, identity)
        if #trials > 30 then return nil, "TPA_GROUP_LIMIT" end
    end
    if #trials == 0 then return nil, "TPA_EMPTY_BUNDLE" end

    return {format = "TPA", trials = trials}
end

local function findMatchingImportTrial(source)
    if source.kind == "custom" then
        return nil, nil, "unsupported_custom_trial"
    end
    if source.kind == "nontrial" then
        return NON_TRIALS_KEY, TP.GetCustomTrialName(NON_TRIALS_KEY)
    end
    if source.zoneId and TP.GetTrialData(source.zoneId) then
        local key = "zone:" .. tostring(source.zoneId)
        return key, TP.GetCustomTrialName(key)
    end
    return nil, nil, "missing"
end

local function importMechanics(text)
    if not Custom._EnsureTables() then
        return false, "SAVED_DATA_NOT_READY"
    end
    local source, parseError = parseCustomExport(text)
    if not source then return false, parseError end

    local plan, firstTrialKey, firstTrialName, totalImported = {}, nil, nil, 0
    for _, sourceTrial in ipairs(source.trials or {}) do
        local destinationTrialKey, destinationTrialName, matchStatus = findMatchingImportTrial(sourceTrial)
        if not destinationTrialKey then
            if matchStatus == "unsupported_custom_trial" then
                return false, "TPA_UNSUPPORTED_GROUP"
            end
            return false, "TPA_UNKNOWN_GROUP"
        end

        if not firstTrialKey then
            firstTrialKey, firstTrialName = destinationTrialKey, destinationTrialName
        end

        local storedMechanics = TP.SV.customMechanics[destinationTrialKey]
        local existing = type(storedMechanics) == "table" and storedMechanics or {}
        local usedTitles = {}
        for _, current in ipairs(existing) do
            usedTitles[string.lower(current.title or "")] = true
        end
        local prepared = {}
        for _, incoming in ipairs(sourceTrial.mechanics or {}) do
            local imported = incoming
            local baseTitle = TP.TrimText(imported.title or "Imported Assignment", 44)
            local uniqueTitle, suffix = baseTitle, 2
            while usedTitles[string.lower(uniqueTitle)] do
                uniqueTitle = TP.TrimText(baseTitle, 36) .. " (Imported " .. tostring(suffix) .. ")"
                suffix = suffix + 1
            end
            usedTitles[string.lower(uniqueTitle)] = true
            imported.title = uniqueTitle
            imported.boss = nil
            imported.id = nil
            table.insert(prepared, imported)
        end
        table.insert(plan, {trialKey = destinationTrialKey, mechanics = prepared})
        totalImported = totalImported + #prepared
    end


    -- Share one ID index across the entire import batch.
    local used_ids = Custom._IndexMechanicIds()
    for _, trialPlan in ipairs(plan) do
        local target = TP.GetCustomMechanics(trialPlan.trialKey)
        for _, mechanic in ipairs(trialPlan.mechanics) do
            mechanic.id = Custom._CreateMechanicId(used_ids)
            table.insert(target, mechanic)
        end
    end
    return true, totalImported, firstTrialKey, firstTrialName, #plan
end

TP.ImportCustomMechanics = importMechanics
