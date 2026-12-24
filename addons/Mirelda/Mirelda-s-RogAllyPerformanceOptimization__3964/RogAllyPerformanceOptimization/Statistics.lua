-- One clock and two buckets. Charge the preceding interval before a transition.
local Rapo = RAPO_Handheld
local Output = Rapo.output
local Statistics = {}
local fsrModeOrder = { "4", "3", "2", "1" }
local countedModes = {}
for _, code in ipairs(fsrModeOrder) do countedModes[code] = true end
local sessionStats, lifetimeStats, lastFlushAtMs
local reportState = "ready"

local function getTableOrEmpty(stats)
    if type(stats) == "table" then return stats end
    return {}
end

local function toNonnegativeNumber(n)
    local value = tonumber(n)
    if value and value >= 0 and value < math.huge then return value end
    return 0
end

local function normalizeBucket(stats, isLegacy)
    stats = getTableOrEmpty(stats)
    if isLegacy then
        stats.totalTimeMs = nil
    else
        stats.totalTimeMs = toNonnegativeNumber(stats.totalTimeMs)
        -- Historical per-level time has no region identity. Leave it intact.
        stats.cyrodiilTimeMs = toNonnegativeNumber(stats.cyrodiilTimeMs)
    end
    stats.activeTimeMs, stats.lockTimeMs = toNonnegativeNumber(stats.activeTimeMs), toNonnegativeNumber(stats.lockTimeMs)
    stats.fsrTimeMs = getTableOrEmpty(stats.fsrTimeMs)
    for _, code in ipairs(fsrModeOrder) do stats.fsrTimeMs[code] = toNonnegativeNumber(stats.fsrTimeMs[code]) end
    return stats
end

local function hasData(stats)
    if stats.activeTimeMs > 0 or stats.lockTimeMs > 0 then return true end
    for _, code in ipairs(fsrModeOrder) do
        if stats.fsrTimeMs[code] > 0 then return true end
    end
    return false
end

local function archiveLegacyStats(old, mode, source)
    if type(source) ~= "table" then return end
    local destination = normalizeBucket(old[mode], true)
    local times = getTableOrEmpty(source.fsrTimeMs)
    destination.activeTimeMs = destination.activeTimeMs + toNonnegativeNumber(source.activeTimeMs)
    destination.lockTimeMs = destination.lockTimeMs + toNonnegativeNumber(source.lockTimeMs)
    for _, code in ipairs(fsrModeOrder) do
        destination.fsrTimeMs[code] = destination.fsrTimeMs[code] + toNonnegativeNumber(times[code])
    end
    if hasData(destination) then old[mode] = destination end
end

local function initializeBuckets()
    local root = getTableOrEmpty(Rapo.saved.stats)
    Rapo.saved.stats = root
    root.byMode = getTableOrEmpty(root.byMode)
    local old = getTableOrEmpty(getTableOrEmpty(root.old).byMode)
    if (tonumber(root.schemaVersion) or 0) < 2 then
        for mode, source in pairs(root.byMode) do archiveLegacyStats(old, mode, source) end
        archiveLegacyStats(old, "45fps", root)
        root.activeTimeMs, root.lockTimeMs, root.fsrTimeMs = nil, nil, nil
        root.schemaVersion, root.byMode = 2, {}
    end
    root.migratedToModeBuckets = true
    for mode, source in pairs(old) do
        old[mode] = normalizeBucket(source, true)
        if not hasData(old[mode]) then old[mode] = nil end
    end
    if next(old) then root.old = { byMode = old } else root.old = nil end
    for mode in pairs(Rapo.profiles) do root.byMode[mode] = normalizeBucket(root.byMode[mode]) end
    sessionStats, lifetimeStats = normalizeBucket(), root.byMode[Rapo.activeMode]
end

function Statistics.initialize()
    -- A failed migration never publishes a session or starts its clock.
    pcall(initializeBuckets)
end

function Statistics.start()
    -- Repeated activations while disabled must not discard loading time.
    if sessionStats and not lastFlushAtMs then lastFlushAtMs = GetGameTimeMilliseconds() end
end

local function addInterval(stats, elapsedMs, code)
    -- Read and add every affected counter before committing the first one.
    local total = stats.totalTimeMs + elapsedMs
    if not Rapo.isPaused() then
        local active = stats.activeTimeMs + elapsedMs
        local locked = Rapo.controller.isLocked() and stats.lockTimeMs + elapsedMs
        -- Visits count active time at any setting, including manual Off and
        -- missing readbacks. Outside visits only recognized levels accrue time.
        if Rapo.isInCyrodiil() then
            stats.cyrodiilTimeMs = stats.cyrodiilTimeMs + elapsedMs
        elseif countedModes[code] then
            stats.fsrTimeMs[code] = stats.fsrTimeMs[code] + elapsedMs
        end
        if locked then stats.lockTimeMs = locked end
        stats.activeTimeMs = active
    end
    stats.totalTimeMs = total
end

local function chargeInterval(session, lifetime, elapsedMs)
    if Rapo.saved.stats.byMode[Rapo.activeMode] ~= lifetime then return false end
    local code = Rapo.graphics.actual.fsr
    addInterval(lifetime, elapsedMs, code)
    addInterval(session, elapsedMs, code)
    return true
end

-- Only the current values cross the output boundary. Neither a statistics
-- bucket nor a live settings table can be retained by a chat callback.
local function sendBucket(kind, stats)
    local times = stats.fsrTimeMs
    local current = Rapo.graphics.actual.fsr
    if not Rapo.enabled and kind == "session" then current = Rapo.graphics.readFsr() end
    Output.statistics(kind, stats.totalTimeMs, stats.activeTimeMs, stats.lockTimeMs,
        current, Rapo.activeMode, times["1"], times["2"], times["3"], times["4"],
        kind ~= "old" and stats.cyrodiilTimeMs or nil)
end

-- The options tooltip never keeps references to the live account, the
-- session bucket or the last UI selection. A manual view does not chat.
local function copyBucket(bucket)
    if not bucket then return end
    local times = bucket.fsrTimeMs
    return {
        totalTimeMs = bucket.totalTimeMs, activeTimeMs = bucket.activeTimeMs,
        lockTimeMs = bucket.lockTimeMs, cyrodiilTimeMs = bucket.cyrodiilTimeMs,
        fsrTimeMs = { ["1"] = times["1"], ["2"] = times["2"], ["3"] = times["3"], ["4"] = times["4"] },
    }
end

function Statistics.snapshot()
    Statistics.flush()
    if not sessionStats then return end
    local old = Rapo.saved.stats.old
    return {
        session = copyBucket(sessionStats), lifetime = copyBucket(lifetimeStats),
        old = copyBucket(old and old.byMode[Rapo.activeMode]), fsr = Rapo.graphics.readFsr(),
    }
end

function Statistics.flush()
    local previousAtMs = lastFlushAtMs
    if not previousAtMs then return end
    local nowMs = GetGameTimeMilliseconds()
    -- A nested event may have stopped accounting or settled a later interval.
    -- Discard the stale outer reading, but still rebase a real clock reset.
    if not lastFlushAtMs or (previousAtMs ~= lastFlushAtMs and nowMs < lastFlushAtMs) then return end
    local elapsedMs = nowMs - lastFlushAtMs
    lastFlushAtMs = nowMs
    if elapsedMs <= 0 then return end
    local ok, charged = pcall(chargeInterval, sessionStats, lifetimeStats, elapsedMs)
    if not ok or not charged then
        -- Never retry a damaged or detached bucket on subsequent wakeups.
        lastFlushAtMs, sessionStats, lifetimeStats = nil, nil, nil
    end
end

-- A flush can run inside an unfinished transition. Keep chat callbacks
-- outside accounting, after the complete setting group has been published.
local function outputReport(isManual)
    sendBucket(isManual and "session" or "periodic", sessionStats)
    if not isManual then return end
    if not lifetimeStats or Rapo.saved.stats.byMode[Rapo.activeMode] ~= lifetimeStats then return end
    sendBucket("lifetime", lifetimeStats)
    local old = Rapo.saved.stats.old
    if old and old.byMode[Rapo.activeMode] then sendBucket("old", old.byMode[Rapo.activeMode]) end
end

local function refreshReport()
    Statistics.flush()
    Rapo.graphics.poll()
end

-- Keep nested queries from flushing or polling in the middle of a report.
local function report(isManual)
    if reportState ~= "ready" or not sessionStats then return end
    reportState = "sending"
    if isManual then
        local ok, failure = pcall(refreshReport)
        if not ok then
            reportState = "ready"
            error(failure) -- preserve control and setting errors
        end
    end
    -- A bad report must not stop accounting or fail every periodic check.
    reportState = sessionStats and pcall(outputReport, isManual) and "ready" or "disabled"
end

function Statistics.reportIfDue()
    report(false)
end

function Statistics.report()
    report(true)
end

Rapo.statistics = Statistics
