CombatCue = CombatCue or {}
local CombatCue = CombatCue
-- Session-only observations. Target IDs are transient and never saved.
CombatCue.Calibration = {}
local C = CombatCue.Calibration
function C.New() return { samples = {}, count = 0, serial = 0 } end
local function positive(value)
    return type(value) == "number" and value == value and value > 0 and value < math.huge
end
-- Recent absolute log errors, scored against the factor available before each hit.
-- The band is descriptive and is not a guarantee of future coverage.
local BAND_CAPACITY, BAND_MIN = 32, 16
local function bandRadius(sample)
    if not sample or (sample.residualCount or 0) < BAND_MIN then return nil end
    if sample.radius then return sample.radius end
    local ordered = {}
    for i = 1, sample.residualCount do ordered[i] = sample.residuals[i] end
    table.sort(ordered)
    sample.radius = ordered[math.min(#ordered, math.ceil(0.8 * (#ordered + 1)))]
    return sample.radius
end
function C.Band(store, key)
    local sample = key and store.samples[key]
    local radius = bandRadius(sample)
    if not radius then return nil end
    return { lower = math.exp(-radius), upper = math.exp(radius), n = sample.residualCount,
        scored = sample.bandScored or 0, covered = sample.bandCovered or 0 }
end
-- This is a heuristic penalty signal, not a probability of a correct recommendation.
function C.BandRisk(bands, chance, multiplier)
    chance = math.max(0, math.min(1, chance or 0))
    multiplier = math.max(1, multiplier or 1.5)
    local total, weight = 0, 0
    for _, class in ipairs({ "normal", "critical" }) do
        local band = bands and bands[class]
        local w = class == "normal" and (1 - chance) or chance * multiplier
        if band and (band.scored or 0) >= 8 and w > 0 then
            local coverage = (band.covered or 0) / band.scored
            total = total + w * math.max(0, (0.8 - coverage) / 0.8)
            weight = weight + w
        end
    end
    return weight > 0 and math.min(1, total / weight) or nil
end
local function scoreBand(sample, residual)
    local radius = bandRadius(sample)
    if not radius then return end
    sample.bandScored = (sample.bandScored or 0) + 1
    if residual <= radius then sample.bandCovered = (sample.bandCovered or 0) + 1 end
end
function C.Key(fingerprint, targetId, abilityId, kind, damageType, hitClass)
    if not targetId or targetId <= 0 then return nil end
    return table.concat({ fingerprint or "?", targetId, abilityId, kind, damageType or "?", hitClass or "normal" }, ":")
end
-- Keep target conditions separate from the build and transient target ID in
-- reports. Health bands match the context fingerprint used for training.
function C.TargetContext(target)
    if type(target) ~= "table" then return "unknown" end
    local health = type(target.health) == "number" and math.max(0, math.min(1, target.health)) or 1
    return table.concat({ tostring(target.kind or "unknown"), "armor " .. tostring(target.armor or "unknown"),
        "critical resistance " .. tostring(target.critResistance or "unknown"),
        "health band " .. tostring(math.floor(health * 10)) }, " / ")
end
function C.StateLabel(playerEffects, targetEffects)
    return "player " .. (playerEffects and playerEffects ~= "" and playerEffects or "none")
        .. " / target " .. (targetEffects and targetEffects ~= "" and targetEffects or "none")
end
function C.Expected(store, fingerprint, target, ability, kind, damageType, chance, multiplier)
    local normalKey = C.Key(fingerprint, target, ability, kind, damageType, "normal")
    local criticalKey = C.Key(fingerprint, target, ability, kind, damageType, "critical")
    local normal, n, normalWeight = C.Factor(store, normalKey)
    local critical, c, criticalWeight = C.Factor(store, criticalKey)
    chance = math.max(0, math.min(1, chance or 0))
    multiplier = math.max(1, multiplier or 1.5)
    local weight = (1 - chance) + chance * multiplier
    local quality = ((1 - chance) * normalWeight + chance * multiplier * criticalWeight) / weight
    local samples = chance <= 0 and n or (chance >= 1 and c or math.max(n, c))
    local normalError, criticalError = C.Error(store, normalKey), C.Error(store, criticalKey)
    local observedWeight = (1 - chance) * normalWeight + chance * multiplier * criticalWeight
    local error = observedWeight > 0 and ((1 - chance) * normalWeight * (normalError or 0.6)
        + chance * multiplier * criticalWeight * (criticalError or 0.6)) / observedWeight or nil
    return ((1 - chance) * normal + chance * multiplier * critical) / weight, samples, quality, error
end
-- Session-only prequential metrics include rejected training outliers. Each
-- calibrated prediction uses the factor available before the hit was observed.
local function metricAccumulator()
    return { n = 0, absolute = 0, squared = 0, signed = 0, observed = 0, percentage = 0, percentageN = 0 }
end
local function addMetric(row, predicted, observed)
    local error = predicted - observed
    row.n, row.absolute, row.squared = row.n + 1, row.absolute + math.abs(error), row.squared + error * error
    row.signed, row.observed = row.signed + error, row.observed + observed
    if observed >= 1 then
        row.percentage, row.percentageN = row.percentage + math.abs(error) / observed, row.percentageN + 1
    end
end
local function mergeMetric(into, row)
    for key, value in pairs(row) do into[key] = (into[key] or 0) + value end
end
local function summarizeMetric(row)
    if row.n <= 0 then return nil end
    return { n = row.n, meanError = row.signed / row.n, mae = row.absolute / row.n, rmse = math.sqrt(row.squared / row.n),
        relativeBias = row.observed > 0 and row.signed / row.observed or nil,
        mape = row.percentageN > 0 and row.percentage / row.percentageN or nil, mapeN = row.percentageN }
end
local function recordMetrics(store, key, observed, predicted, context)
    local scale = context and context.scale or 1
    if not positive(scale) or observed * scale > 1e100 or predicted * scale > 1e100 then return end
    local metrics = store.metrics or { rows = {}, count = 0, serial = 0 }
    store.metrics = metrics
    local row = metrics.rows[key]
    if not row then
        if metrics.count >= 512 then
            local oldest, age
            for candidate, item in pairs(metrics.rows) do
                if not age or item.seen < age then oldest, age = candidate, item.seen end
            end
            if not oldest then return end
            metrics.rows[oldest], metrics.count = nil, metrics.count - 1
        end
        context = context or {}
        row = { labels = { ability = tostring(context.ability or "unknown"),
            component = table.concat({ tostring(context.component or "unknown"), tostring(context.damageType or "?"),
                tostring(context.hitClass or "?") }, "/"),
            build = tostring(context.build or "unknown"), target = tostring(context.target or "unknown"),
            state = tostring(context.state or "unknown"), hit = tostring(context.hitClass or "unknown"),
            context = tostring(context.targetContext or "unknown") },
            raw = metricAccumulator(), calibrated = metricAccumulator(), rejected = 0 }
        metrics.rows[key], metrics.count = row, metrics.count + 1
    end
    metrics.serial = metrics.serial + 1
    row.seen = metrics.serial
    local factor = context and context.predictedFactor
    if not positive(factor) or factor < 0.5 or factor > 1.5 then factor = C.Factor(store, key) end
    addMetric(row.raw, predicted * scale, observed * scale)
    addMetric(row.calibrated, predicted * factor * scale, observed * scale)
    local ratio = observed / predicted
    if ratio < 0.25 or ratio > 4 then row.rejected = row.rejected + 1 end
end
function C.Metrics(store, dimension)
    local valid = { all = true, ability = true, component = true, build = true, target = true,
        state = true, hit = true, context = true }
    if not valid[dimension] then return nil end
    local groups = {}
    for _, row in pairs(store.metrics and store.metrics.rows or {}) do
        local label = dimension == "all" and "all retained hits" or row.labels[dimension]
        local group = groups[label]
        if not group then
            group = { label = label, raw = metricAccumulator(), calibrated = metricAccumulator(), rejected = 0 }
            groups[label] = group
        end
        mergeMetric(group.raw, row.raw)
        mergeMetric(group.calibrated, row.calibrated)
        group.rejected = group.rejected + row.rejected
    end
    local result = {}
    for _, group in pairs(groups) do
        group.raw, group.calibrated = summarizeMetric(group.raw), summarizeMetric(group.calibrated)
        result[#result + 1] = group
    end
    table.sort(result, function(a, b)
        if a.raw.n == b.raw.n then return a.label < b.label end
        return a.raw.n > b.raw.n
    end)
    return result
end
function C.MetricLines(store, dimension)
    local groups = C.Metrics(store, dimension)
    if not groups then return { "Choose all, ability, component, build, target, state, hit or context." } end
    local lines = {}
    local function describe(m)
        return string.format("MAE %.1f RMSE %.1f mean %+.1f bias %+.1f%% MAPE %s", m.mae, m.rmse, m.meanError,
            (m.relativeBias or 0) * 100, m.mape and string.format("%.1f%%", m.mape * 100) or "n/a")
    end
    for _, group in ipairs(groups) do
        lines[#lines + 1] = string.format("%s · n=%d · rejected=%d · raw %s · calibrated %s",
            group.label, group.raw.n, group.rejected, describe(group.raw), describe(group.calibrated))
    end
    if #lines == 0 then lines[1] = "No session calibration metrics recorded." end
    return lines
end
function C.Observe(store, key, observed, predicted, context)
    if not key or not positive(observed) or not positive(predicted) then return end
    recordMetrics(store, key, observed, predicted, context)
    local ratio = observed / predicted
    if ratio < 0.25 or ratio > 4 then
        -- Rejected training outliers still count against the prior band's coverage.
        local existing = store.samples[key]
        if existing and bandRadius(existing) then
            local factor = C.Factor(store, key)
            scoreBand(existing, math.abs(math.log(ratio / factor)))
        end
        return
    end
    store.serial = (store.serial or 0) + 1
    local sample = store.samples[key]
    if not sample then
        if store.count >= 512 then
            local oldestKey, oldest = nil, math.huge
            for candidate, row in pairs(store.samples) do
                if (row.seen or 0) < oldest then oldestKey, oldest = candidate, row.seen or 0 end
            end
            if not oldestKey then return end
            store.samples[oldestKey], store.count = nil, store.count - 1
        end
        sample = { n = 0, mean = ratio, variance = 0 }
        store.samples[key], store.count = sample, store.count + 1
    end
    -- Score the previous estimate before incorporating this observation.
    if sample.n >= 6 then
        local factor = C.Factor(store, key)
        local error = math.min(1, math.abs(ratio / factor - 1))
        sample.errorN = (sample.errorN or 0) + 1
        sample.errorMean = sample.errorMean and (sample.errorMean + 0.15 * (error - sample.errorMean)) or error
        local residual = math.abs(math.log(ratio / factor))
        scoreBand(sample, residual)
        sample.residuals = sample.residuals or {}
        sample.residualIndex = (sample.residualIndex or 0) % BAND_CAPACITY + 1
        sample.residuals[sample.residualIndex] = residual
        sample.residualCount = math.min(BAND_CAPACITY, (sample.residualCount or 0) + 1)
        sample.radius = nil
    end
    sample.seen = store.serial
    sample.n = sample.n + 1
    if sample.n > 1 then
        local delta = ratio - sample.mean
        sample.mean = sample.mean + 0.15 * delta
        sample.variance = 0.85 * (sample.variance + 0.15 * delta * delta)
    end
end
-- Prequential error is available after four predictions made from prior samples.
function C.Error(store, key)
    local sample = key and store.samples[key]
    if not sample or (sample.errorN or 0) < 4 then return nil end
    return math.max(0, math.min(1, sample.errorMean or 0)), sample.errorN
end
function C.Factor(store, key)
    local sample = key and store.samples[key]
    if not sample or sample.n < 6 then return 1, sample and sample.n or 0, 0 end
    -- Shrink uncertain estimates toward the model and limit their influence.
    local weight = sample.n / (sample.n + 12 + 30 * sample.variance)
    local factor = 1 + (sample.mean - 1) * weight
    return math.max(0.5, math.min(1.5, factor)), sample.n, weight
end
