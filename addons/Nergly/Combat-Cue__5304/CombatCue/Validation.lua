-- Session-only comparison of individual observed hits against pre-hit estimates.
CombatCueValidation = {}
local V = CombatCueValidation
function V.New() return { rows = {}, count = 0, dropped = 0, targetLabels = {}, targetCount = 0,    blocked = {}, blockedCount = 0, blockedDropped = 0 } end
local function positive(value)
    return type(value) == "number" and value == value and value > 0 and value < math.huge
end
-- Compact session labels keep long build fingerprints out of chat.
local function labelHash(value)
    local text, hash = tostring(value or "?"), 17
    for i = 1, #text do hash = (hash * 31 + string.byte(text, i)) % 2147483647 end
    return string.format("%08x", hash)
end-- Blocked results do not identify the unblocked damage or critical class.-- Keep them separate from prediction metrics and calibration samples.function V.RecordBlocked(store, ability, name, kind, damageType, observed, context)    if not ability or not kind or not damageType then return end    store.blocked, store.blockedCount, store.blockedDropped = store.blocked or {}, store.blockedCount or 0, store.blockedDropped or 0    local key = table.concat({ context or "?", ability, kind, damageType }, "/")    local row = store.blocked[key]    if not row then        if store.blockedCount >= 128 then store.blockedDropped = store.blockedDropped + 1; return end        row = { name = name or tostring(ability), kind = kind, damageType = damageType, n = 0, values = 0, total = 0 }        store.blocked[key], store.blockedCount = row, store.blockedCount + 1    end    row.n = row.n + 1    if type(observed) == "number" and observed == observed and observed >= 0 and observed < math.huge then        row.values, row.total = row.values + 1, row.total + observed    endendfunction V.BlockedLines(store)    local rows, lines = {}, {}    for _, row in pairs(store.blocked or {}) do rows[#rows + 1] = row end    table.sort(rows, function(a, b)        if a.n == b.n then return a.name < b.name end        return a.n > b.n    end)    if #rows == 0 then return { "No matched blocked hits yet." } end    lines[1] = "Blocked results are reported separately. Unblocked damage and critical status are unknown."    for i = 1, math.min(12, #rows) do        local row = rows[i]        lines[#lines + 1] = string.format("%s %s %s · %d blocked · %s", row.name, row.kind, row.damageType, row.n,            row.values > 0 and string.format("mean reported value %.0f (%d values)", row.total / row.values, row.values)                or "no reported value")    end    if (store.blockedDropped or 0) > 0 then lines[#lines + 1] = "Additional blocked contexts dropped at the session limit." end    return linesend
function V.Record(store, ability, name, kind, damageType, critical, predicted, observed, context, raw, metadata)
    if not ability or not positive(predicted) or not positive(observed) then return end
    metadata = type(metadata) == "table" and metadata or {}
    local key = table.concat({ context or "?", ability, kind, damageType, critical and "critical" or "normal",
        metadata.calibrated and "calibrated" or "raw" }, "/")
    local row = store.rows[key]
    if not row then
        if store.count >= 128 then store.dropped = (store.dropped or 0) + 1; return end
        store.targetLabels, store.targetCount = store.targetLabels or {}, store.targetCount or 0
        local target = "unknown"
        if metadata.target then
            target = store.targetLabels[metadata.target]
            if not target then
                store.targetCount = store.targetCount + 1
                target = "T" .. tostring(store.targetCount)
                store.targetLabels[metadata.target] = target
            end
        end
        row = { name = name or tostring(ability), kind = kind, damageType = damageType,
            ability = ability, build = metadata.build and labelHash(metadata.build) or "?",
            target = target, critical = critical, calibrated = metadata.calibrated == true, n = 0, predicted = 0, observed = 0,
            absoluteError = 0, absoluteUnits = 0, squaredError = 0, rawAbsoluteError = 0, rawPredicted = 0,
            rawMetricCount = 0, rawObserved = 0, rawAbsoluteUnits = 0, rawSquaredError = 0 }
        store.rows[key], store.count = row, store.count + 1
    end
    row.n = row.n + 1
    row.predicted, row.observed = row.predicted + predicted, row.observed + observed
    row.absoluteError = row.absoluteError + math.abs(observed - predicted) / observed
    row.absoluteUnits = row.absoluteUnits + math.abs(observed - predicted)
    row.squaredError = row.squaredError + (observed - predicted) ^ 2
    local rawPrediction = positive(raw) and raw or (not metadata.calibrated and predicted or nil)
    if rawPrediction then
        local error = observed - rawPrediction
        row.rawMetricCount = row.rawMetricCount + 1
        row.rawObserved = row.rawObserved + observed
        row.rawAbsoluteError = row.rawAbsoluteError + math.abs(error) / observed
        row.rawAbsoluteUnits = row.rawAbsoluteUnits + math.abs(error)
        row.rawSquaredError = row.rawSquaredError + error * error
        row.rawPredicted = row.rawPredicted + rawPrediction
    end
end
-- Aggregate existing bounded rows on demand. No additional per-hit storage is needed.
function V.Summary(store, dimension)
    local groups = {}
    for _, row in pairs(store.rows) do
        local key, name
        if dimension == "ability" then
            key, name = tostring(row.ability), row.name .. " [" .. tostring(row.ability) .. "]"
        elseif dimension == "component" then
            key = table.concat({ row.kind or "?", row.damageType or "?", row.critical and "crit" or "normal" }, "/")
            name = key
        elseif dimension == "build" then key, name = row.build, "Build " .. row.build
        elseif dimension == "target" then key, name = tostring(row.target), "Target " .. tostring(row.target)
        else key, name = "all", "All matched hits" end
        local group = groups[key]
        if not group then
            group = { name = name, n = 0, predicted = 0, observed = 0, absoluteError = 0, absoluteUnits = 0,
                squaredError = 0, rawAbsoluteError = 0, rawPredicted = 0, rawCount = 0, calibratedCount = 0,
                rawMetricCount = 0, rawObserved = 0, rawAbsoluteUnits = 0, rawSquaredError = 0, rawFullCount = 0 }
            groups[key] = group
        end
        local mode = row.calibrated and "calibratedCount" or "rawCount"
        group[mode] = group[mode] + row.n
        for _, field in ipairs({ "n", "predicted", "observed", "absoluteError", "absoluteUnits",
            "squaredError", "rawAbsoluteError", "rawPredicted" }) do
            group[field] = group[field] + (row[field] or 0)
        end
        -- Older saved summaries have raw MAPE and totals, but no raw unit errors.
        local rawN = row.rawMetricCount or ((row.rawPredicted or 0) > 0 and row.n or 0)
        group.rawMetricCount = group.rawMetricCount + rawN
        group.rawObserved = group.rawObserved + (row.rawObserved or (rawN > 0 and row.observed or 0))
        if row.rawAbsoluteUnits and row.rawSquaredError then
            group.rawFullCount = group.rawFullCount + rawN
            group.rawAbsoluteUnits = group.rawAbsoluteUnits + row.rawAbsoluteUnits
            group.rawSquaredError = group.rawSquaredError + row.rawSquaredError
        end
    end
    local rows = {}
    for _, group in pairs(groups) do rows[#rows + 1] = group end
    table.sort(rows, function(a, b) if a.n == b.n then return a.name < b.name end return a.n > b.n end)
    return rows
end
local function rawMetrics(r)
    local n = r.rawMetricCount or 0
    if n == 0 or r.rawPredicted <= 0 then return "raw metrics unavailable" end
    local text = string.format("raw n=%d bias %+.1f%% MAPE %.1f%%", n,
        (r.rawObserved / r.rawPredicted - 1) * 100, r.rawAbsoluteError / n * 100)
    if r.rawFullCount == n then
        text = text .. string.format(" MAE %.0f RMSE %.0f", r.rawAbsoluteUnits / n, math.sqrt(r.rawSquaredError / n))
    else
        text = text .. " MAE/RMSE unavailable"
    end
    return text
end
function V.SummaryLines(store, dimension)
    local rows = V.Summary(store, dimension)
    if #rows == 0 then return { "No matched validation hits yet." } end
    local lines = { "Validation summary · " .. tostring(dimension) .. " · bias is observed versus predicted." }
    for i = 1, math.min(12, #rows) do
        local r = rows[i]
        local mode = r.rawCount > 0 and r.calibratedCount > 0 and "mixed"
            or (r.calibratedCount > 0 and "calibrated" or "raw")
        lines[#lines + 1] = string.format("%s n=%d %s bias %+.1f%% MAPE %.1f%% MAE %.0f RMSE %.0f · %s",
            r.name, r.n, mode, (r.observed / r.predicted - 1) * 100, r.absoluteError / r.n * 100,
            r.absoluteUnits / r.n, math.sqrt(r.squaredError / r.n), rawMetrics(r))
    end
    if (store.dropped or 0) > 0 then lines[#lines + 1] = "Additional contexts dropped at the session limit." end
    return lines
end
function V.Lines(store)
    local rows, lines = {}, {}
    for _, row in pairs(store.rows) do rows[#rows + 1] = row end
    table.sort(rows, function(a, b) return a.n > b.n end)
    if #rows == 0 then return { "No matched validation hits yet." } end
    lines[#lines + 1] = "Validation uses matching unblocked hits. Bias is observed versus predicted."
    for i = 1, math.min(12, #rows) do
        local r = rows[i]
        lines[#lines + 1] = string.format("%s %s %s %s n=%d %s predicted %.0f observed %.0f bias %+.1f%% MAPE %.1f%% MAE %.0f RMSE %.0f",
            r.name, r.kind, r.damageType, r.critical and "crit" or "normal", r.n,
            r.calibrated and "calibrated" or "raw", r.predicted / r.n, r.observed / r.n,
            (r.observed / r.predicted - 1) * 100, r.absoluteError / r.n * 100,
            r.absoluteUnits / r.n, math.sqrt(r.squaredError / r.n))
    end
    local summary = V.Summary(store, "all")[1]
    if summary and summary.calibratedCount > 0 then lines[#lines + 1] = rawMetrics(summary) end
    return lines
end

-- Save only an explicit, bounded summary. Session keys contain target IDs and
-- full build fingerprints and must never be copied into SavedVariables.
function V.Archive(store, archives, metadata)
    if not store or (store.count or 0) == 0 then return false, "No matched hits to save." end
    if type(archives) ~= "table" then return false, "Archive storage is unavailable." end
    metadata = type(metadata) == "table" and metadata or {}
    local snapshot = { schema = 1, count = 0, dropped = store.dropped or 0, rows = {},
        addon = tostring(metadata.addon or "?"):sub(1, 32), client = tostring(metadata.client or "?"):sub(1, 64),
        api = tonumber(metadata.api) or 0, profile = tostring(metadata.profile or "?"):sub(1, 32),
        calibrated = metadata.calibrated == true, resistance = tonumber(metadata.resistance) or 0,
        critResistance = tonumber(metadata.critResistance) or -1 }
    local keys, modes = {}, {}
    for key in pairs(store.rows or {}) do keys[#keys + 1] = key end
    table.sort(keys)
    for _, key in ipairs(keys) do
        if snapshot.count >= 128 then break end
        local row = store.rows[key]
        modes[row.calibrated and "calibrated" or "raw"] = true
        local copy = { ability = row.ability, name = tostring(row.name or "?"):sub(1, 100),
            kind = row.kind, damageType = row.damageType, critical = row.critical == true,
            build = row.build, target = row.target, calibrated = row.calibrated == true }
        for _, field in ipairs({ "n", "predicted", "observed", "absoluteError", "absoluteUnits",
            "squaredError", "rawAbsoluteError", "rawPredicted", "rawMetricCount", "rawObserved",
            "rawAbsoluteUnits", "rawSquaredError" }) do
            if row[field] ~= nil then copy[field] = row[field] end
        end
        snapshot.count = snapshot.count + 1
        snapshot.rows[snapshot.count] = copy
    end
    snapshot.mode = modes.raw and modes.calibrated and "mixed" or (modes.calibrated and "calibrated" or "raw")
    while #archives >= 8 do table.remove(archives, 1) end
    archives[#archives + 1] = snapshot
    return true, #archives
end
function V.ArchiveLines(archives, index, dimension)
    if type(archives) ~= "table" or #archives == 0 then return { "No saved validation summaries." } end
    if not index then
        local lines = {}
        for i, row in ipairs(archives) do
            lines[#lines + 1] = string.format("%d · addon %s · client %s · API %s · %s · %d contexts · %s",
                i, row.addon or "?", row.client or "?", tostring(row.api or "?"), row.profile or "?",
                row.count or 0, row.mode or (row.calibrated and "calibrated" or "raw"))
        end
        return lines
    end
    local row = archives[index]
    if type(row) ~= "table" or row.schema ~= 1 then return { "Saved validation summary unavailable." } end
    local lines = { string.format("Saved summary %d · client %s · API %s · profile at save %s · armor assumption %s.",
        index, row.client or "?", tostring(row.api or "?"), row.profile or "?", tostring(row.resistance or "?")) }
    for _, line in ipairs(V.SummaryLines(row, dimension or "all")) do lines[#lines + 1] = line end
    return lines
end
function V.ForgetArchive(archives, index)
    if type(archives) ~= "table" or type(index) ~= "number" or index % 1 ~= 0
        or index < 1 or index > #archives then return false end
    table.remove(archives, index)
    return true
end
