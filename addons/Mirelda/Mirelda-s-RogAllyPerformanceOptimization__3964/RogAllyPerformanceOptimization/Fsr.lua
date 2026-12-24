-- Owns active-time scheduling, task identity and switch authority. Only
-- FsrDecisions interprets the evidence passed to each observation.
local Rapo = RAPO_Handheld
local Output = Rapo.output
local Graphics, FsrDecisions = Rapo.graphics, Rapo.fsrDecisions
local Fsr = {}
Rapo.fsr = Fsr

local OFF_RECOVERY_DELAY_MS = 500

local lastSwitchAtMs, lastSwitchOrigin, offRecoveryDueAtMs
local hasAttemptedOffRecovery = false
local evaluations, evaluationEndedAtMs = {}, {}
local relapseWindow
local fsrEvidence = FsrDecisions.createFsrEvidence()

local function reportReviewEnd(direction, evaluation, reason, meanFps, recentFps, rawFps, supportMs, isInCombat, submitted)
    local checks, lowHits, severeHits = FsrDecisions.getReviewCounts(evaluation.evidence)
    Output.reviewEnded(direction, reason, checks, lowHits, severeHits,
        meanFps, recentFps, rawFps, supportMs, isInCombat, submitted)
end

-- Only detached tasks are reported. Owners finish the entire transition
-- (including sampling and any rapid re-lock) before delivering these facts.
function Fsr.reportReset(reason, score, up, down)
    if up then reportReviewEnd("up", up, reason) end
    if down then reportReviewEnd("down", down, reason) end
    if score > 0 then
        local retained = reason == "energySaving" or reason == "unlock"
        Output.scoreState(retained and "retained" or "reset", score, reason)
    end
end

local function cancelObservations()
    local up, down = evaluations.up, evaluations.down
    evaluations.up, evaluations.down, relapseWindow = nil, nil, nil
    return up, down
end

function Fsr.resetObservations()
    local up, down = cancelObservations()
    FsrDecisions.resetWindows(fsrEvidence)
    Fsr.reportReset("energySaving", FsrDecisions.getDowngradeScore(fsrEvidence), up, down)
end

-- Retire regional evidence, including Off and relapse tasks. An actual
-- switch still incurs its physical cooldown on the other side of a gate.
function Fsr.resetEnvironment()
    local score = FsrDecisions.getDowngradeScore(fsrEvidence)
    local up, down = cancelObservations()
    fsrEvidence = FsrDecisions.createFsrEvidence()
    lastSwitchOrigin = nil
    evaluationEndedAtMs.up, evaluationEndedAtMs.down = nil, nil
    offRecoveryDueAtMs, hasAttemptedOffRecovery = nil, false
    return score, up, down
end

local function isDowngrade(direction)
    return direction == "down" or direction == "emergency"
end

function Fsr.onSettingChanged(beforeCode, newCode, origin, isLate)
    offRecoveryDueAtMs, hasAttemptedOffRecovery = nil, false
    lastSwitchOrigin = nil
    local confirmed, floor = Rapo.controller.canObserveLock()
    local mayEscalate = origin == "down" and confirmed and not isLate and not Rapo.isFsrSuspended()
    local evidence = FsrDecisions.createFsrEvidence(mayEscalate, floor == Rapo.combatView)
    local score = FsrDecisions.getDowngradeScore(fsrEvidence)
    fsrEvidence = evidence
    local up, down = cancelObservations()
    Rapo.sampling.resetHistory(Graphics.getChangedFrameAtMs("fsr"))
    local recoveryOrigin, steps, kept = Rapo.controller.onFsrChanged(origin)

    if origin == "startup" then
        if evidence == fsrEvidence then Output.fsrChanged(beforeCode, newCode, origin, isLate) end
    elseif origin ~= "external" or not Rapo.isWithinLoadGuard() then
        lastSwitchAtMs = Rapo.getActiveTimeMs()
        if evidence == fsrEvidence and origin ~= "priorRegion" then
            evaluationEndedAtMs.up, evaluationEndedAtMs.down = lastSwitchAtMs, lastSwitchAtMs
            lastSwitchOrigin = origin
            Output.fsrChanged(beforeCode, newCode, origin, isLate)
        end
    end
    Fsr.reportReset(origin, score, up, down)
    if recoveryOrigin then Output.recoveryInterrupted(recoveryOrigin, origin, steps, kept) end
end

-- One attempt per observed Off episode. No delayed callback can outlive it.
function Fsr.checkOff(activeNowMs)
    if not Rapo.canAdjust() or Rapo.isFsrSuspended() or hasAttemptedOffRecovery
        or not Graphics.isConfirmed("fsr", "0") then return end
    if not offRecoveryDueAtMs then
        offRecoveryDueAtMs = activeNowMs + OFF_RECOVERY_DELAY_MS
        Output.fsrOff()
    elseif activeNowMs >= offRecoveryDueAtMs and Graphics.canSubmit("fsr") then
        local dueAtMs = offRecoveryDueAtMs
        local _, wasSubmitted = Graphics.request("fsr", "3", "recovery", Fsr.canCommitSwitch)
        -- A synchronous confirmation may already have replaced this episode.
        if wasSubmitted and offRecoveryDueAtMs == dueAtMs then
            offRecoveryDueAtMs, hasAttemptedOffRecovery = nil, true
        end
    end
end

local function isLevelAvailable(direction)
    local code = Graphics.actual.fsr
    if Rapo.isFsrSuspended() or not code or code == "0" or Graphics.isPending("fsr") then return false end
    if isDowngrade(direction) then return code ~= "1" end
    return code ~= "4"
end

-- The load-guard clock can synchronously dispatch a settings or pause event.
-- Read the published level after the clock, including on a repeated check.
local function canSwitch(direction)
    return Rapo.canAdjust() and isLevelAvailable(direction)
end

local function getAvailability(direction)
    if canSwitch(direction) then return "available" end
    if Graphics.isConfirmed("fsr", direction == "down" and "1" or "4") then return "atLimit" end
    return "blocked"
end

-- Losing a readback and then confirming the same level starts a new sample
-- segment, but does not constitute a switch or reset a running cooldown.
local function hasObservedFsr()
    return Rapo.sampling.isObservedFsr(Graphics.getChangedFrameAtMs("fsr"))
end

-- An upgrade also needs a positive interval after the latest FPS gap.
local function getUpgradeObservationAtMs()
    if not Graphics.isPending("fsr") then
        return Rapo.sampling.getObservedAtMs(Graphics.getChangedFrameAtMs("fsr"))
    end
end

-- Graphics invokes this again after the final readback, before it takes
-- ownership of the write. Off recovery is independent of FPS evidence.
function Fsr.canCommitSwitch(origin, target)
    if origin == "recovery" then
        local dueAtMs = offRecoveryDueAtMs
        return target == "3" and dueAtMs ~= nil and Rapo.canAdjust() and not Rapo.isFsrSuspended()
            and Rapo.getActiveTimeMs() >= dueAtMs and dueAtMs == offRecoveryDueAtMs
            and not hasAttemptedOffRecovery and Graphics.isConfirmed("fsr", "0")
    end
    if not canSwitch(origin) or not Rapo.sampling.isCurrentObservation() then return false end
    if not isLevelAvailable(origin) or not hasObservedFsr() then return false end
    local level = tonumber(Graphics.actual.fsr)
    if isDowngrade(origin) then
        local isInCombat = IsUnitInCombat("player")
        return target == tostring(level - 1) and Rapo.sampling.isObservationValid()
            and Rapo.controller.canObserveLock(isInCombat)
    end
    -- Stage 2 owns an already qualified upgrade. It can finish during a
    -- normal recovery, even if maximum view has not yet been restored.
    return origin == "up" and target == tostring(level + 1)
        and not Rapo.controller.isLocked() and not IsUnitInCombat("player")
        and Rapo.sampling.isObservationValid() and getUpgradeObservationAtMs() ~= nil
end

local function requestSwitch(direction)
    local level = tonumber(Graphics.actual.fsr)
    if not level then return end
    local target = tostring(level + (isDowngrade(direction) and -1 or 1))
    if Fsr.canCommitSwitch(direction, target) then
        local _, submitted = Graphics.request("fsr", target, direction, Fsr.canCommitSwitch)
        return not not submitted
    end
    return false
end

-- The decision layer cannot call the engine. A pressure or relapse award
-- yields one pair, a recovery at most two. Snapshot all scalars and clear
-- both slots before the first output, including on a balance-only change.
local scoreChanges = { details = {} }
local reviewSummary = {}
local function publishScoreChanges(fps, rawFps, elapsedMs, lowDurationMs, sinceDowngradeMs)
    local details = scoreChanges.details
    if not scoreChanges[1] and not details.state then return end
    local points, total, extra, extraTotal = scoreChanges[1], scoreChanges[2], scoreChanges[3], scoreChanges[4]
    local first, second = details.first, details.second
    local state, balance, reason = details.state, details.total, details.reason
    scoreChanges[1], scoreChanges[2], scoreChanges[3], scoreChanges[4] = nil, nil, nil, nil
    details.first, details.second, details.state, details.total, details.reason = nil, nil, nil, nil, nil
    if points then Output.scoreChanged(points, total, first, fps, rawFps, elapsedMs, lowDurationMs) end
    if extra then Output.scoreChanged(extra, extraTotal, second, fps, rawFps, elapsedMs, lowDurationMs) end
    if state then Output.scoreState(state, balance, reason, fps, rawFps, sinceDowngradeMs) end
end

function Fsr.cancelRelapse()
    relapseWindow = nil
end

function Fsr.handleRecoveryResult(origin, result, confirmedStepCount, elapsedMs, lowDurationMs, activeNowMs)
    if Rapo.isFsrSuspended() then return end
    local _, _, action = FsrDecisions.observeRecoveryResult(fsrEvidence, origin, result,
        confirmedStepCount, elapsedMs, lowDurationMs, scoreChanges)
    if action == "watchRelapse" then
        relapseWindow = {
            endsAtMs = activeNowMs + Rapo.relapseWindowMs,
            viewRevision = Graphics.viewRevision,
            evidence = FsrDecisions.createRelapseEvidence(),
        }
    end
    publishScoreChanges(nil, nil, elapsedMs, lowDurationMs)
end

function Fsr.observeRelapse(rawFps, activeNowMs)
    if not relapseWindow then return end
    if activeNowMs > relapseWindow.endsAtMs or Graphics.viewRevision ~= relapseWindow.viewRevision then
        relapseWindow = nil
        return
    end
    local _, _, action = FsrDecisions.observeRelapse(fsrEvidence, relapseWindow.evidence,
        Rapo.activeThresholds, rawFps, scoreChanges)
    if action == "finishRelapse" then relapseWindow = nil end
    publishScoreChanges(nil, rawFps)
end

-- Every automatic upgrade uses the same evidence and shared cooldown.
-- Only a manual change or Off recovery has a separate baseline delay.
local function getUpgradeWaitMs(activeNowMs)
    local endedAtMs = evaluationEndedAtMs.up
    local directionAtMs = endedAtMs and endedAtMs + Rapo.upCooldownMs or 0
    local switchAtMs = lastSwitchAtMs and lastSwitchAtMs + Rapo.switchCooldownMs or 0
    local externalAtMs = 0
    if lastSwitchOrigin == "external" or lastSwitchOrigin == "recovery" then
        externalAtMs = lastSwitchAtMs + Rapo.upExternalMs
    end
    return math.max(directionAtMs, switchAtMs, externalAtMs) - activeNowMs
end

-- A confirmed automatic downgrade can bypass only the switch cooldown.
-- The direction cooldown always applies, even during the emergency period.
local function getDowngradeCooldown(activeNowMs)
    local endedAtMs = evaluationEndedAtMs.down
    local isSwitchCooling = lastSwitchAtMs and activeNowMs - lastSwitchAtMs < Rapo.switchCooldownMs
    local followsNormalDowngrade = lastSwitchOrigin == "down" and isSwitchCooling
    local isCooling = (endedAtMs and activeNowMs - endedAtMs < Rapo.downCooldownMs)
        or (isSwitchCooling and not followsNormalDowngrade)
    return followsNormalDowngrade and activeNowMs - lastSwitchAtMs or nil, isCooling
end

local function beginEvaluation(direction, delayMs, fps, highMs)
    if not canSwitch(direction) or evaluations[direction] then return end
    local activeNowMs = Rapo.getActiveTimeMs()
    -- Logging or either clock read can invalidate the qualifying sample.
    -- Stage 1 has already consumed it. Do not create a stale task.
    if not Rapo.sampling.isObservationValid() or not isLevelAvailable(direction) then return end
    if direction == "up" then
        if not getUpgradeObservationAtMs() or getUpgradeWaitMs(activeNowMs) > 0 then return end
    else
        if not hasObservedFsr() then return end
        local sinceDowngradeMs, isCooling = getDowngradeCooldown(activeNowMs)
        if isCooling or sinceDowngradeMs then return end
    end
    evaluations[direction] = {
        nextCheckAtMs = activeNowMs + delayMs,
        observedUntilMs = direction == "down" and activeNowMs or nil,
        evidence = FsrDecisions.createReviewEvidence(direction, activeNowMs),
    }
    Output.reviewStarted(direction, delayMs, fps, highMs)
    return true
end

function Fsr.hasPendingDowngrade()
    return not Rapo.isFsrSuspended() and (evaluations.down ~= nil or Graphics.isPending("fsr"))
end

-- A real write still needs its readback. An unavailable FSR setting may
-- suspend a review, but cannot prevent release after sustained recovery.
function Fsr.blocksEarlyUnlock()
    return Fsr.hasPendingDowngrade() and (Graphics.isPending("fsr") or isLevelAvailable("down"))
end

function Fsr.leaveLock()
    FsrDecisions.resetDowngradeAdmission(fsrEvidence)
    local score, down = FsrDecisions.getDowngradeScore(fsrEvidence), evaluations.down
    if down then
        local evidence = fsrEvidence
        evaluations.down = nil
        local endedAtMs = Rapo.getActiveTimeMs()
        if evidence == fsrEvidence then evaluationEndedAtMs.down = endedAtMs end
    end
    -- The partial Stage 1 window and unspent score intentionally survive.
    Fsr.reportReset("unlock", score, nil, down)
end

local function advanceEvaluation(direction, activeNowMs)
    local evaluation = evaluations[direction]
    if not evaluation or activeNowMs < evaluation.nextCheckAtMs then return end
    if not FsrDecisions.isReviewCurrent(evaluation.evidence, activeNowMs) then
        evaluations[direction] = nil
        if direction == "down" then evaluationEndedAtMs.down = activeNowMs end
        reportReviewEnd(direction, evaluation, "expired")
        return
    end
    if direction == "down" and not Rapo.controller.canObserveLock() then return end
    if not canSwitch(direction) then return end
    local isInCombat = IsUnitInCombat("player")
    -- A synchronous event may retire this task, or only its current frame.
    -- In the latter case keep the due check intact for the next observation.
    if evaluations[direction] ~= evaluation or not Rapo.sampling.isObservationValid()
        or not isLevelAvailable(direction) then return end
    local meanFps, supportMs, rawFps, recentFps
    if direction == "down" then
        if not hasObservedFsr() or not Rapo.controller.canObserveLock(isInCombat) then return end
        -- The optional raw value is a new anchor after a gap. It can refute
        -- older pressure but cannot by itself supply an observed interval.
        meanFps, supportMs, rawFps, recentFps = Rapo.sampling.getPressureBlock(evaluation.observedUntilMs)
        evaluation.observedUntilMs = activeNowMs
    else
        rawFps, recentFps, meanFps = Rapo.sampling.getUpgradeReview(Graphics.getChangedFrameAtMs("fsr"))
        if not rawFps or not recentFps or not meanFps then return end
    end
    local _, _, action, delayMs = FsrDecisions.observeReview(evaluation.evidence, Rapo.activeThresholds,
        meanFps, isInCombat, supportMs, rawFps, recentFps, activeNowMs, reviewSummary)
    if action == "requestSwitch" or action == "finishReview" then
        evaluations[direction] = nil
        evaluationEndedAtMs[direction] = activeNowMs
        local reason, submitted = reviewSummary.reason, nil
        if action == "requestSwitch" then submitted = requestSwitch(direction) end
        reportReviewEnd(direction, evaluation, reason, meanFps, recentFps, rawFps, supportMs, not not isInCombat, submitted)
    elseif action == "recheck" then
        -- Do not replay missed checks against a single sample after a stall.
        evaluation.nextCheckAtMs = activeNowMs + delayMs
    end
end

function Fsr.update(fps, activeNowMs)
    if not fps or not Rapo.canAdjust() then return end
    advanceEvaluation("down", activeNowMs)
    -- Both directions share one frame. The first may have invalidated it.
    if Rapo.sampling.isObservationValid() then advanceEvaluation("up", activeNowMs) end
end

function Fsr.observeLowFps(fps, elapsedMs, rawFps, activeNowMs)
    -- Ineligible samples never reach the live clock or the limit reset.
    if Rapo.isFsrSuspended() or not FsrDecisions.canObserveDowngrade(fps, elapsedMs) then return end
    local confirmed, floor = Rapo.controller.canObserveLock()
    if not confirmed then return end
    local availability = getAvailability("down")
    if not Rapo.sampling.isObservationValid() then return end
    if availability == "available" and not hasObservedFsr() then return end
    local sinceDowngradeMs, isCooling = getDowngradeCooldown(activeNowMs)
    -- Keep scoring continued pressure, but do not spend a second full score
    -- while the first review still owns the downgrade decision.
    local evidence = fsrEvidence
    local _, _, action, delayMs = FsrDecisions.observeDowngrade(evidence, Rapo.activeThresholds,
        fps, elapsedMs, availability, scoreChanges, rawFps, sinceDowngradeMs,
        isCooling or evaluations.down ~= nil, floor == Rapo.combatView, evaluations.down ~= nil)
    publishScoreChanges(fps, rawFps, elapsedMs, nil, sinceDowngradeMs)
    if action == "requestEmergency" then
        local submitted = false
        if evidence == fsrEvidence then
            local sinceMs, cooling = getDowngradeCooldown(Rapo.getActiveTimeMs())
            if sinceMs and not cooling and Rapo.sampling.isObservationValid() then submitted = requestSwitch("emergency") end
        end
        Output.reviewEnded("emergency", "persistentSevere", 0, 0, 0, fps, nil, rawFps, nil, nil, submitted)
        return
    end
    if action == "requestReview" and (evidence ~= fsrEvidence or not beginEvaluation("down", delayMs, fps)) then
        Output.reviewEnded("down", "admissionRevoked", 0, 0, 0, fps, nil, rawFps)
    end
end

function Fsr.observeHighFps(elapsedMs)
    -- A pending upgrade owns its qualifying window until it finishes.
    if Rapo.isFsrSuspended() or elapsedMs <= 0 or evaluations.up then return end
    local availability = getAvailability("up")
    if not Rapo.sampling.isObservationValid() then return end
    local isAtMaxView
    if availability == "available" then isAtMaxView = Graphics.isConfirmed("view", Rapo.maxView) end
    local evidence = fsrEvidence
    local _, _, action = FsrDecisions.observeUpgradeContext(evidence, elapsedMs, availability, isAtMaxView)
    if action ~= "readMaxViewMean" then return end

    -- Keep the frame read behind the qualification above. A synchronous
    -- context or baseline replacement invalidates this handoff.
    local frameAtMs = Graphics.getChangedFrameAtMs("view")
    local fps = Rapo.sampling.getMaxViewMeanFps(frameAtMs)
    if evidence ~= fsrEvidence or not Rapo.sampling.isObservationValid() then return end
    local activeNowMs = getUpgradeObservationAtMs()
    if not activeNowMs then return end
    local _, _, nextAction, delayMs = FsrDecisions.observeUpgrade(evidence, Rapo.activeThresholds,
        elapsedMs, fps, getUpgradeWaitMs(activeNowMs), activeNowMs, reviewSummary)
    if nextAction == "requestReview" and not beginEvaluation("up", delayMs, fps, reviewSummary.highMs) then
        Output.reviewEnded("up", "admissionRevoked", 0, 0, 0, fps)
    end
end

-- A committed minimum-quality lock invalidates the earlier upgrade trial.
-- Combat alone may keep it. Stage 1 still ages on the active clock.
function Fsr.enterLock()
    local up = evaluations.up
    evaluations.up, relapseWindow = nil, nil
    return up
end
