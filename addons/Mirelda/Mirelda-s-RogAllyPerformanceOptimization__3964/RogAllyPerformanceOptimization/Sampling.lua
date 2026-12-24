-- One read per rendered frame, independent of how many observers are due.
-- The diagnostic observer can read a frame without advancing the controller.
local Rapo = RAPO_Handheld
local Sampling = {}
Rapo.sampling = Sampling

local cachedFrameAtMs, cachedRawFps, cachedContextRevision
local lastObservationFrameAtMs, excludedFrameAtMs
local observations = {}
local previousAtMs, previousFps = 0, nil
local lockView, lockStartedAtMs
local mainEvidenceMs = 0
local needsAnchor = false
local heldLockPoints
local maxViewSegment, fsrSegment = {}, {}

-- Keep history, but never infer time between this gap and the next value.
function Sampling.interruptCoverage(activeNowMs, revokedFrameAtMs)
    if revokedFrameAtMs and revokedFrameAtMs == excludedFrameAtMs then return end
    heldLockPoints = nil
    previousAtMs, previousFps = activeNowMs, nil
    -- Preserve the FSR identity across a gap in FPS alone.
    -- Earlier covered parts of this pressure review remain usable.
    maxViewSegment = {}
    mainEvidenceMs, needsAnchor = 0, true
end

function Sampling.getFrameAtMs()
    if GetFrameTimeMilliseconds then return GetFrameTimeMilliseconds() end
    return GetGameTimeMilliseconds()
end

function Sampling.readRawFps()
    local frameAtMs = Sampling.getFrameAtMs()
    if frameAtMs ~= cachedFrameAtMs then
        -- Reserve the frame before calling ESO. Nested observers must not
        -- read it a second time or obtain the preceding frame's value.
        cachedFrameAtMs, cachedRawFps, cachedContextRevision = frameAtMs, nil, Rapo.contextRevision
        local rawFps = GetFramerate()
        if cachedFrameAtMs ~= frameAtMs then return nil end
        cachedRawFps = rawFps
    end
    if cachedContextRevision ~= Rapo.contextRevision then return nil end
    return cachedRawFps
end

function Sampling.isValidFps(rawFps)
    return type(rawFps) == "number" and rawFps > 5 and rawFps <= 200
end

local function beginSegment()
    heldLockPoints = nil
    -- A readback confirms a setting, not its effect on an already drawn frame.
    excludedFrameAtMs = Sampling.getFrameAtMs()
    previousAtMs, previousFps = Rapo.getActiveTimeMs(), nil
    needsAnchor = false
    maxViewSegment = {}
    mainEvidenceMs = 0
end

function Sampling.resetHistory(fsrFrameAtMs)
    -- Bind a clean reset to its confirmed setting. A lost and restored
    -- reading before the next sample must establish a fresh anchor.
    observations, fsrSegment = {}, { changedFrameAtMs = fsrFrameAtMs }
    beginSegment()
    fsrSegment.pressureStartAtMs = previousAtMs
    if lockView then lockStartedAtMs = previousAtMs end
end

-- Crossing a region boundary starts a fresh FSR anchor even if the setting
-- did not change. The main and lock controllers retain their own intervals.
function Sampling.resetFsrSegment()
    fsrSegment = {}
end

function Sampling.beginLockWindow(confirmedView)
    if lockView == confirmedView then return end
    beginSegment()
    lockView, lockStartedAtMs = confirmedView, previousAtMs
end

function Sampling.suspendLockWindow()
    if not lockView then return end
    beginSegment()
    lockView, lockStartedAtMs = nil, nil
end

function Sampling.isLockSampleDue(activeNowMs)
    local last = heldLockPoints and heldLockPoints[#heldLockPoints]
    return lockView ~= nil and activeNowMs - (last and last.atMs or previousAtMs) >= Rapo.lockIntervalMs
end

-- A moving player may cancel a tentative cap before the next main vote.
-- Discard the withheld readings and exclude the cancellation frame.
function Sampling.cancelHeldPoints(activeNowMs)
    if not heldLockPoints then return end
    Sampling.interruptCoverage(activeNowMs)
    excludedFrameAtMs = cachedFrameAtMs
end

function Sampling.holdLockPoint(activeNowMs, rawFps, fsrFrameAtMs)
    local frameAtMs = Sampling.getFrameAtMs()
    if not lockView or cachedContextRevision ~= Rapo.contextRevision or cachedRawFps ~= rawFps
        or frameAtMs ~= cachedFrameAtMs or frameAtMs == excludedFrameAtMs
        or frameAtMs == lastObservationFrameAtMs then return end
    if not heldLockPoints or activeNowMs - heldLockPoints[1].atMs >= Rapo.mainIntervalMs then
        heldLockPoints = {}
    end
    local last = heldLockPoints[#heldLockPoints]
    if last and last.frameAtMs == frameAtMs then return end
    heldLockPoints[#heldLockPoints + 1] = {
        atMs = activeNowMs, frameAtMs = frameAtMs, fps = rawFps,
        fsrFrameAtMs = fsrFrameAtMs ~= frameAtMs and fsrFrameAtMs or nil,
    }
end

-- A stalled render can span a provisional lock point and the main vote.
-- The triggering frame belongs only to the detector, even on rejection.
function Sampling.removeProbeFrame(frameAtMs)
    local last = heldLockPoints and heldLockPoints[#heldLockPoints]
    if last and last.frameAtMs == frameAtMs then
        table.remove(heldLockPoints)
        if #heldLockPoints == 0 then heldLockPoints = nil end
    end
end

-- Pure revalidation of a frame already delivered by the active wake. An
-- external event can revoke a sample while a caller is inside a game getter.
-- Do not query ESO again between this check and the state transition.
function Sampling.isObservationValid()
    return lastObservationFrameAtMs ~= nil and cachedFrameAtMs == lastObservationFrameAtMs
        and excludedFrameAtMs ~= lastObservationFrameAtMs and cachedContextRevision == Rapo.contextRevision
end

function Sampling.isCurrentObservation()
    local frameAtMs = Sampling.getFrameAtMs()
    return lastObservationFrameAtMs == frameAtMs and Sampling.isObservationValid()
end

-- Linear interpolation over each observed interval gives the two endpoints
-- half the interval's weight apiece. Clip the oldest interval at the exact
-- boundary. Accumulate differences to preserve a constant 42.6 FPS exactly.
local function calculateMeanFps(startAtMs, rawFps)
    local weightedDifference, durationMs = 0, 0
    for index = #observations, 1, -1 do
        local interval = observations[index]
        if interval.endAtMs <= startAtMs then break end
        local coveredMs = interval.endAtMs - math.max(startAtMs, interval.startAtMs)
        local fraction = coveredMs / (interval.endAtMs - interval.startAtMs)
        local meanFps = interval.endFps + (interval.startFps - interval.endFps) * fraction / 2
        weightedDifference = weightedDifference + (meanFps - rawFps) * coveredMs
        durationMs = durationMs + coveredMs
    end
    if durationMs > 0 then return rawFps + weightedDifference / durationMs, durationMs end
end

-- Stage 1 normally reuses the lock mean. After a lost FSR readback use
-- only the confirmed part of that window. Its first anchor has no weight.
function Sampling.getLockPressureFps(lockMeanFps)
    local startAtMs = fsrSegment.pressureStartAtMs
    if not lockStartedAtMs or not previousFps or not fsrSegment.changedFrameAtMs
        or previousAtMs <= startAtMs then return end
    if startAtMs <= math.max(lockStartedAtMs, previousAtMs - Rapo.lockWindowMs) then return lockMeanFps end
    local meanFps = calculateMeanFps(startAtMs, previousFps)
    return meanFps
end

-- The new endpoint after a gap has no duration. Pass it separately from
-- the covered part of this block so the review can veto stale pressure.
function Sampling.getPressureBlock(fromMs)
    local newest = observations[#observations]
    if not lockStartedAtMs or not previousFps or not newest or not fsrSegment.changedFrameAtMs then return end
    local startAtMs = math.max(fromMs, lockStartedAtMs, fsrSegment.pressureStartAtMs,
        previousAtMs - Rapo.downBlockMs)
    local meanFps, supportMs = calculateMeanFps(startAtMs, previousFps)
    if not supportMs then return end
    local anchorFps = newest.endAtMs ~= previousAtMs and previousFps or nil
    -- Only a fully covered suffix within this vote can show relief. Require
    -- both endpoints of the latest interval so a lone spike is insufficient.
    local recentMs = Rapo.downRecentMs
    local recentMean, coveredMs = calculateMeanFps(math.max(startAtMs, previousAtMs - recentMs), previousFps)
    local recentFps = not anchorFps and coveredMs and coveredMs >= recentMs and
        math.min(recentMean, newest.startFps, newest.endFps) or nil
    return meanFps, supportMs, anchorFps, recentFps
end

-- Start at the first valid endpoint AFTER confirmation. The confirmation
-- frame itself, a new setting or a gap cannot extend the previous segment.
local function trackSetting(segment, changedFrameAtMs, frameAtMs)
    if not changedFrameAtMs or frameAtMs == changedFrameAtMs then
        segment.changedFrameAtMs, segment.startedAtMs = nil, nil
    elseif not segment.startedAtMs or changedFrameAtMs ~= segment.changedFrameAtMs then
        segment.changedFrameAtMs, segment.startedAtMs = changedFrameAtMs, previousAtMs
    end
end

-- No clock reads here. The same check also runs after the last reentrant
-- pre-submit getter. The first new FSR anchor cannot spend a due review.
-- A gap in FPS alone does not change this setting boundary.
function Sampling.isObservedFsr(changedFrameAtMs)
    return previousFps ~= nil and changedFrameAtMs ~= nil and changedFrameAtMs == fsrSegment.changedFrameAtMs
        and previousAtMs > fsrSegment.pressureStartAtMs
end

-- An upgrade also requires a covered interval after that first anchor.
function Sampling.getObservedAtMs(changedFrameAtMs)
    if Sampling.isObservedFsr(changedFrameAtMs) and previousAtMs > fsrSegment.startedAtMs then
        return previousAtMs
    end
end

function Sampling.getMaxViewMeanFps(changedFrameAtMs)
    local segment = maxViewSegment
    if not segment.startedAtMs or segment.changedFrameAtMs ~= changedFrameAtMs
        or not Sampling.isCurrentObservation() or segment ~= maxViewSegment then return end
    local startAtMs = math.max(maxViewSegment.startedAtMs, fsrSegment.startedAtMs or 0,
        previousAtMs - Rapo.normalWindowMs)
    if previousAtMs <= startAtMs then return end
    local meanFps = calculateMeanFps(startAtMs, previousFps)
    return meanFps
end

-- A pending upgrade still uses its own FSR boundary after losing maximum
-- view. Both windows end at the same supported observation.
function Sampling.getUpgradeReview(changedFrameAtMs)
    if not Sampling.getObservedAtMs(changedFrameAtMs) then return end
    local startAtMs = math.max(fsrSegment.startedAtMs, lockStartedAtMs or 0)
    local windowMs = lockStartedAtMs and Rapo.lockWindowMs or Rapo.normalWindowMs
    local recentFps = calculateMeanFps(math.max(startAtMs, previousAtMs - Rapo.upRecentMs), previousFps)
    local currentFps = calculateMeanFps(math.max(startAtMs, previousAtMs - windowMs), previousFps)
    return previousFps, recentFps, currentFps
end

-- A real interval is valid at most twice the expected sampling period.
-- Drop the pending main duration on a break, but keep earlier observations
-- for time-clipped smoothing. Only the first sample of a new setting may
-- use a constant estimate from a known boundary.
local function appendPoint(atMs, rawFps, intervalMs, coveredMs)
    local elapsedMs = atMs - previousAtMs
    local isValidInterval = not needsAnchor and elapsedMs > 0 and elapsedMs <= 2 * intervalMs
    if isValidInterval then
        observations[#observations + 1] = {
            startAtMs = previousAtMs, endAtMs = atMs,
            startFps = previousFps or rawFps, endFps = rawFps,
        }
    else
        mainEvidenceMs = 0
        -- The gap may be inside a batch of held lock points. Its last
        -- interval alone cannot reconnect an earlier upgrade segment.
        maxViewSegment.startedAtMs, fsrSegment.startedAtMs = nil, nil
    end
    previousAtMs, previousFps, needsAnchor = atMs, rawFps, false
    return isValidInterval and coveredMs + elapsedMs or 0
end

-- Deliver one observation. The lock and the main clock use different
-- amounts of covered time. Early unlock alone uses the extra short mean.
function Sampling.observe(activeNowMs, isMainDue, maxViewFrameAtMs, fsrFrameAtMs, resumedFrameAtMs)
    local frameAtMs = Sampling.getFrameAtMs()
    if resumedFrameAtMs and resumedFrameAtMs ~= frameAtMs then return end
    if frameAtMs == excludedFrameAtMs or frameAtMs == lastObservationFrameAtMs then return end
    lastObservationFrameAtMs = frameAtMs
    local rawFps = Sampling.readRawFps()
    if not Sampling.isCurrentObservation() then return end
    local cutoffAtMs = activeNowMs - Rapo.historyWindowMs - Rapo.historyMarginMs
    while observations[1] and observations[1].endAtMs < cutoffAtMs do
        table.remove(observations, 1)
    end
    if not Sampling.isValidFps(rawFps) then
        Sampling.interruptCoverage(activeNowMs)
        return nil, nil, 0, 0
    end
    -- Only a matching reset can contribute its very first interval.
    if not fsrFrameAtMs or fsrFrameAtMs ~= fsrSegment.changedFrameAtMs then
        fsrSegment.pressureStartAtMs = activeNowMs
    end
    local intervalMs = lockView and Rapo.lockIntervalMs or Rapo.mainIntervalMs
    local elapsedMs = 0
    -- Resolve a tentative cap only on a clean observation. Preserve the
    -- time of each original endpoint without replaying missed decisions.
    if heldLockPoints then
        if activeNowMs - heldLockPoints[1].atMs < Rapo.mainIntervalMs then
            for _, point in ipairs(heldLockPoints) do
                if point.fsrFrameAtMs ~= fsrFrameAtMs then
                    fsrSegment.pressureStartAtMs, fsrSegment.startedAtMs = activeNowMs, nil
                end
                elapsedMs = appendPoint(point.atMs, point.fps, intervalMs, elapsedMs)
            end
        end
        heldLockPoints = nil
    end
    elapsedMs = appendPoint(activeNowMs, rawFps, intervalMs, elapsedMs)
    trackSetting(maxViewSegment, maxViewFrameAtMs, frameAtMs)
    trackSetting(fsrSegment, fsrFrameAtMs, frameAtMs)
    if elapsedMs <= 0 then return rawFps, rawFps, 0, 0 end
    local mainElapsedMs = mainEvidenceMs + elapsedMs
    mainEvidenceMs = isMainDue and 0 or mainElapsedMs
    local windowStartAtMs = lockStartedAtMs and math.max(lockStartedAtMs, activeNowMs - Rapo.lockWindowMs)
        or activeNowMs - Rapo.normalWindowMs
    local fps = calculateMeanFps(windowStartAtMs, rawFps)
    local unlockMeanFps
    if isMainDue and lockStartedAtMs then
        -- Center sums on the existing mean to reduce cancellation near a narrow threshold.
        unlockMeanFps = calculateMeanFps(math.max(lockStartedAtMs, activeNowMs - Rapo.unlockWindowMs), fps)
    end
    return fps, rawFps, elapsedMs, mainElapsedMs, unlockMeanFps
end
