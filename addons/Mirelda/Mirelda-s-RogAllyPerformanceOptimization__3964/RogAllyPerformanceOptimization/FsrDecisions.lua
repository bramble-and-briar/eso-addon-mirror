-- FSR evidence belongs to the caller's instance. Decisions consume only
-- delivered observations and the selected policy, with no engine calls.
local Rapo = RAPO_Handheld
local FsrDecisions = {}
Rapo.fsrDecisions = FsrDecisions

-- Policy fills this stable table once, before observation begins.
local RULES = Rapo.rules
local MIN_WINDOW_FPS = 20

local function clearIntervals(intervals)
    for i = #intervals, 1, -1 do intervals[i] = nil end
end

local function resetDowngradeWindow(window)
    window.elapsedMs, window.lowDurationMs, window.severeDurationMs = 0, 0, 0
    clearIntervals(window.lowIntervals)
    clearIntervals(window.severeIntervals)
end

local function resetPressureWindows(evidence)
    resetDowngradeWindow(evidence.normalDowngradeWindow)
    resetDowngradeWindow(evidence.combatDowngradeWindow)
end

local function resetUpgradeWindow(window)
    clearIntervals(window.highIntervals)
    window.highDurationMs, window.belowMaxViewDurationMs = 0, 0
end

-- Earned points survive release. The exception belongs to a single
-- uninterrupted episode, never to a balance of points or blocked requests.
function FsrDecisions.resetDowngradeAdmission(evidence)
    evidence.isDowngradeHeld = false
    evidence.emergency = nil
end

function FsrDecisions.resetWindows(evidence)
    FsrDecisions.resetDowngradeAdmission(evidence)
    resetPressureWindows(evidence)
    resetUpgradeWindow(evidence.upgradeWindow)
end

function FsrDecisions.createFsrEvidence(mayEscalate, isAtCombatFloor)
    local evidence = {
        downgradeScore = 0,
        normalDowngradeWindow = { lowIntervals = {}, severeIntervals = {} },
        combatDowngradeWindow = { lowIntervals = {}, severeIntervals = {} },
        upgradeWindow = { highIntervals = {} },
    }
    FsrDecisions.resetWindows(evidence)
    if mayEscalate then
        evidence.emergency = {
            isAtCombatFloor = isAtCombatFloor, severeDurationMs = 0,
            supportMs = 0, evaluatedSinceSwitchMs = 0,
        }
    end
    return evidence
end

function FsrDecisions.createReviewEvidence(direction, activeNowMs)
    return {
        direction = direction, checkCount = 0, lowCheckCount = 0, severeCheckCount = 0,
        qualifiedAtMs = activeNowMs,
    }
end

-- Upgrade evidence ages out as its window ends. A short confirmation
-- after a recovered tail can use its final instant. Ordinary pressure
-- votes have their own finite check budget, with no additional deadline.
function FsrDecisions.isReviewCurrent(review, activeNowMs)
    if review.direction == "up" then return activeNowMs - review.qualifiedAtMs < RULES.upWindowMs end
    return not review.pressureExpiresAtMs or activeNowMs <= review.pressureExpiresAtMs
end

function FsrDecisions.createRelapseEvidence()
    return { consecutiveLowCount = 0 }
end

-- These snapshots expose only completed facts. The scheduler never reads
-- private evidence or interprets the decision's status and reason.
function FsrDecisions.getDowngradeScore(evidence)
    return evidence.downgradeScore
end

function FsrDecisions.getReviewCounts(evidence)
    return evidence.checkCount, evidence.lowCheckCount, evidence.severeCheckCount
end

local function addDowngradeScore(evidence, points, scoreLog, reason)
    evidence.downgradeScore = evidence.downgradeScore + points
    if scoreLog then
        -- Copy the running total before the next addition or consumption.
        -- Keep the flat pair contract for callers without a detail record.
        if scoreLog.details then
            if #scoreLog == 0 then scoreLog.details.first = reason else scoreLog.details.second = reason end
        end
        scoreLog[#scoreLog + 1] = points
        scoreLog[#scoreLog + 1] = evidence.downgradeScore
    end
end

local function recordBalance(scoreLog, state, total, reason)
    if scoreLog and scoreLog.details then
        local details = scoreLog.details
        details.state, details.total, details.reason = state, total, reason
    end
end

-- Store adjacent hits as one interval. Downgrades use eligible lock time
-- and spend one track at its target. Upgrades use active timestamps and
-- retain the exact unexpired overlap until a review is actually requested.
local function updateHitDuration(intervals, durationMs, startAtMs, endAtMs, isHit, windowMs, targetMs, otherFloorMs)
    local cutoffAtMs = endAtMs - windowMs
    -- A full window of observations at the other floor displaces all
    -- earlier unspent intervals, even across multiple short visits.
    local otherCutoffMs = otherFloorMs and otherFloorMs - windowMs
    local expired = 0
    while intervals[expired + 1] and (intervals[expired + 1].endAtMs <= cutoffAtMs
        or (otherCutoffMs and intervals[expired + 1].otherFloorMs <= otherCutoffMs)) do
        expired = expired + 1
        local interval = intervals[expired]
        durationMs = durationMs - (interval.endAtMs - interval.startAtMs)
    end
    if expired > 0 then
        for i = 1, #intervals do intervals[i] = intervals[i + expired] end
    end
    local oldest = intervals[1]
    if oldest and oldest.startAtMs < cutoffAtMs then
        durationMs = durationMs - (cutoffAtMs - oldest.startAtMs)
        oldest.startAtMs = cutoffAtMs
    end
    if not isHit then return durationMs, false end

    startAtMs = math.max(startAtMs, cutoffAtMs)
    local newest = intervals[#intervals]
    if newest and newest.endAtMs == startAtMs and newest.otherFloorMs == otherFloorMs then
        newest.endAtMs = endAtMs
    else
        intervals[#intervals + 1] = { startAtMs = startAtMs, endAtMs = endAtMs, otherFloorMs = otherFloorMs }
    end
    durationMs = durationMs + (endAtMs - startAtMs)
    if not targetMs or durationMs < targetMs then return durationMs, false end
    clearIntervals(intervals)
    return 0, true
end

local function observePressure(window, limits, lockMeanFps, lockElapsedMs, otherFloorMs)
    local startAtMs = window.elapsedMs
    window.elapsedMs = startAtMs + lockElapsedMs
    local lowMet, severeMet
    window.lowDurationMs, lowMet = updateHitDuration(window.lowIntervals, window.lowDurationMs,
        startAtMs, window.elapsedMs, lockMeanFps < limits.dropFps, RULES.downWindowMs, RULES.downLowMs, otherFloorMs)
    window.severeDurationMs, severeMet = updateHitDuration(window.severeIntervals, window.severeDurationMs,
        startAtMs, window.elapsedMs, lockMeanFps < limits.severeFps, RULES.downWindowMs, RULES.downSevereMs, otherFloorMs)
    return (lowMet and RULES.downLowPoints or 0) + (severeMet and RULES.downSeverePoints or 0),
        lowMet and (severeMet and "lowAndSevere" or "low") or "severe"
end

-- Record measured time separately from elapsed time. A small hole reduces
-- confidence without becoming a fictitious recovery. A long gap, recovery
-- or different floor ends the one exception allowed after a normal change.
local function observeEmergencyPressure(evidence, limits, lockMeanFps, rawFps, lockElapsedMs,
    sinceDowngradeMs, isAtCombatFloor)
    local trial = evidence.emergency
    if not trial then return false end
    if not sinceDowngradeMs or trial.isAtCombatFloor ~= isAtCombatFloor
        or (lockMeanFps >= limits.unlockFps and rawFps >= limits.unlockFps) then
        evidence.emergency = nil
        return false
    end
    local severe = lockMeanFps < limits.emergencyFps and rawFps >= MIN_WINDOW_FPS
        and rawFps < limits.emergencyFps
    -- Both endpoints are relative to the confirmed downgrade.
    local elapsedMs = sinceDowngradeMs - trial.evaluatedSinceSwitchMs
    local freshMs = math.min(lockElapsedMs, elapsedMs)
    if freshMs <= 0 then return false end
    if elapsedMs - freshMs > RULES.emergencyGapMs then
        evidence.emergency = nil
        return false
    end
    trial.supportMs = trial.supportMs + freshMs
    trial.evaluatedSinceSwitchMs = sinceDowngradeMs
    if severe then trial.severeDurationMs = trial.severeDurationMs + freshMs end
    -- Do not let a long cooldown dilute a real respite at the start.
    local otherMs = trial.supportMs - trial.severeDurationMs
    if otherMs * 100 > RULES.emergencyWindowMs * (100 - RULES.emergencySeverePercent) then
        evidence.emergency = nil
        return false
    end
    return severe and sinceDowngradeMs >= RULES.emergencyWindowMs
        and trial.supportMs * 100 >= sinceDowngradeMs * RULES.emergencyCoveragePercent
        and trial.severeDurationMs * 100 >= trial.supportMs * RULES.emergencySeverePercent
end

-- Check eligibility before the caller reads any reentrant clock. The same
-- boundary applies when a sample is delivered directly to the decision.
function FsrDecisions.canObserveDowngrade(lockMeanFps, lockElapsedMs)
    if not lockMeanFps then return false, "missingFps" end
    if lockMeanFps < MIN_WINDOW_FPS then return false, "belowWindowFloor" end
    if lockElapsedMs <= 0 then return false, "noInterval" end
    return true
end

-- sinceDowngradeMs exists only inside the automatic downgrade
-- exception. mustWait covers both a live review and ordinary cooldown.
function FsrDecisions.observeDowngrade(evidence, limits, lockMeanFps, lockElapsedMs, availability,
    scoreLog, rawFps, sinceDowngradeMs, mustWait, isAtCombatFloor, isReviewPending)
    local accepted, reason = FsrDecisions.canObserveDowngrade(lockMeanFps, lockElapsedMs)
    if not accepted then return "ignored", reason, "none" end
    if availability == "atLimit" then
        if evidence.downgradeScore > 0 then
            recordBalance(scoreLog, "reset", evidence.downgradeScore, "lowestLevel")
        end
        evidence.downgradeScore = 0
        resetPressureWindows(evidence)
        FsrDecisions.resetDowngradeAdmission(evidence)
        return "missed", "lowestLevel", "none"
    end
    if availability ~= "available" then return "ignored", "directionBlocked", "none" end

    local mayEscalate = observeEmergencyPressure(evidence, limits,
        lockMeanFps, rawFps, lockElapsedMs, sinceDowngradeMs, isAtCombatFloor)
    local points = 0
    if not evidence.isDowngradeHeld then
        -- The two confirmed view floors have different costs. Unspent
        -- durations advance only at their own floor. Awarded points are shared.
        local window = isAtCombatFloor and evidence.combatDowngradeWindow or evidence.normalDowngradeWindow
        local other = isAtCombatFloor and evidence.normalDowngradeWindow or evidence.combatDowngradeWindow
        local award
        points, award = observePressure(window, limits, lockMeanFps, lockElapsedMs, other.elapsedMs)
        if points > 0 then addDowngradeScore(evidence, points, scoreLog, award) end
    end
    if evidence.downgradeScore >= RULES.downScoreTarget then
        local needsNewLow = evidence.isDowngradeHeld and (lockMeanFps >= limits.dropFps or rawFps >= limits.dropFps)
        if mustWait or (sinceDowngradeMs and not mayEscalate) or needsNewLow then
            -- Only the transition into a hold is noteworthy, not every
            -- subsequent sample arriving while that hold is still active.
            if not evidence.isDowngradeHeld then
                recordBalance(scoreLog, "held", evidence.downgradeScore,
                    isReviewPending and "reviewPending" or mustWait and "cooldown" or "awaitPressure")
            end
            evidence.isDowngradeHeld = true
            return "observing", "holdScore", "none"
        end
        -- Spend once before logging or live admission can revoke the frame.
        recordBalance(scoreLog, "spent", evidence.downgradeScore,
            mayEscalate and "persistentSevere" or "pressureReady")
        evidence.isDowngradeHeld = false
        evidence.downgradeScore = 0
        resetPressureWindows(evidence)
        if mayEscalate then
            evidence.emergency = nil
            return "met", "persistentSevere", "requestEmergency"
        end
        return "met", "pressureReady", "requestReview", RULES.downCheckMs
    end
    if points > 0 then return "observing", "scoreAdded", "none" end
    return "observing", "collectingPressure", "none"
end

function FsrDecisions.observeUpgradeContext(evidence, mainElapsedMs, availability, isAtMaxView)
    if mainElapsedMs <= 0 then return "ignored", "noInterval", "none" end
    local window = evidence.upgradeWindow
    if availability == "atLimit" then
        resetUpgradeWindow(window)
        return "missed", "highestLevel", "none"
    end
    if availability ~= "available" then return "ignored", "directionBlocked", "none" end
    if not isAtMaxView then
        window.belowMaxViewDurationMs = window.belowMaxViewDurationMs + mainElapsedMs
        if window.belowMaxViewDurationMs >= RULES.upGraceMs then
            resetUpgradeWindow(window)
            return "missed", "graceExpired", "none"
        end
        return "observing", "belowMaxView", "none"
    end
    window.belowMaxViewDurationMs = 0
    return "met", "maxViewConfirmed", "readMaxViewMean"
end

function FsrDecisions.observeUpgrade(evidence, limits, mainElapsedMs, maxViewMeanFps, waitMs, activeNowMs, summary)
    if not maxViewMeanFps then return "ignored", "noMaxViewMean", "none" end
    if maxViewMeanFps < MIN_WINDOW_FPS then return "ignored", "belowWindowFloor", "none" end
    local window = evidence.upgradeWindow
    -- Combat, missing samples and time below maximum view supply no credit.
    -- Effective time still ages older intervals. Pauses freeze that clock.
    local high = maxViewMeanFps >= limits.upFps
    window.highDurationMs = updateHitDuration(window.highIntervals, window.highDurationMs,
        activeNowMs - mainElapsedMs, activeNowMs, high, RULES.upWindowMs)
    if waitMs > 0 then return "observing", "waitingForCooldown", "none" end
    if high and window.highDurationMs >= RULES.upHighMs then
        if summary then summary.highMs = window.highDurationMs end
        resetUpgradeWindow(window)
        return "met", "headroomReady", "requestReview", RULES.upCheckMs
    end
    return "observing", "collectingHeadroom", "none"
end

-- The votes describe the full blocks. A covered suffix can suspend an
-- otherwise qualified switch but cannot rewrite the preceding observations.
-- Reconfirm the qualifying branch with a fresh, independent block each time.
local function confirmDowngradePressure(evidence, thresholdFps, meanFps, supportMs, anchorFps, recentFps, activeNowMs)
    if not evidence.pressureExpiresAtMs then
        if not recentFps or recentFps < thresholdFps then
            return "met", "pressureConfirmed", "requestSwitch"
        end
        evidence.pressureExpiresAtMs = activeNowMs + RULES.downCheckMs
    elseif FsrDecisions.isReviewCurrent(evidence, activeNowMs) and not anchorFps
        and supportMs and supportMs >= RULES.downMinSupportMs
        and recentFps and recentFps < thresholdFps and meanFps < thresholdFps then
        return "met", "pressureReconfirmed", "requestSwitch"
    end
    -- Short confirmations consume the original budget without earning more
    -- votes. Never extend that first deadline or schedule an unusable check.
    if evidence.checkCount >= evidence.checkLimit or activeNowMs + RULES.downConfirmMs > evidence.pressureExpiresAtMs then
        return "missed", "pressureExpired", "finishReview"
    end
    return "observing", "confirmingPressure", "recheck", RULES.downConfirmMs
end

local function observeDowngradeReview(evidence, limits, meanFps, isInCombat, supportMs, anchorFps, recentFps, activeNowMs)
    -- The first delivered check binds the whole row. Later combat changes
    -- do not alter the check limit or either target.
    if not evidence.checkLimit then
        evidence.isCombatReview = isInCombat
        if evidence.isCombatReview then
            evidence.checkLimit = RULES.combatChecks
            evidence.lowTargetHits, evidence.severeTargetHits = RULES.combatLowHits, RULES.combatSevereHits
        else
            evidence.checkLimit = RULES.normalChecks
            evidence.lowTargetHits, evidence.severeTargetHits = RULES.normalLowHits, RULES.normalSevereHits
        end
    end
    -- An isolated endpoint after a gap can refute a vote but has no weight.
    if not evidence.pressureExpiresAtMs and supportMs and supportMs >= RULES.downMinSupportMs then
        if anchorFps then meanFps = math.max(meanFps, anchorFps) end
        if meanFps < limits.reviewDropFps then evidence.lowCheckCount = evidence.lowCheckCount + 1 end
        if meanFps < limits.reviewSevereFps then evidence.severeCheckCount = evidence.severeCheckCount + 1 end
    end
    local lowQualified = evidence.lowCheckCount >= evidence.lowTargetHits
    if lowQualified or evidence.severeCheckCount >= evidence.severeTargetHits then
        local thresholdFps = lowQualified and limits.reviewDropFps or limits.reviewSevereFps
        return confirmDowngradePressure(evidence, thresholdFps, meanFps, supportMs, anchorFps, recentFps, activeNowMs)
    end
    local remaining = evidence.checkLimit - evidence.checkCount
    if evidence.lowCheckCount + remaining < evidence.lowTargetHits
        and evidence.severeCheckCount + remaining < evidence.severeTargetHits then
        return "missed", "reviewUnreachable", "finishReview"
    end
    return "observing", "checkingPressure", "recheck", RULES.downCheckMs
end

-- Preserve the variable arity of the original API. Only a completed
-- observation's reason is copied to the optional output record.
local function describeReview(summary, status, reason, ...)
    if summary then summary.reason = reason end
    return status, reason, ...
end

-- A review has no 20 FPS exclusion or maximum-view requirement. For a
-- downgrade rawFps is present only when the block ended at a new anchor.
function FsrDecisions.observeReview(evidence, limits, meanFps, isInCombat, supportMs, rawFps, recentFps, activeNowMs, summary)
    evidence.checkCount = evidence.checkCount + 1
    if evidence.direction == "down" then
        return describeReview(summary,
            observeDowngradeReview(evidence, limits, meanFps, isInCombat, supportMs, rawFps, recentFps, activeNowMs))
    end
    local hasHeadroom = not isInCombat and math.min(meanFps, recentFps) >= limits.upReviewFps
    if hasHeadroom and rawFps >= limits.upReviewFloorFps then
        return describeReview(summary, "met", "headroomConfirmed", "requestSwitch")
    end
    if evidence.checkCount >= RULES.upChecks then return describeReview(summary, "missed", "checksExhausted", "finishReview") end
    if hasHeadroom then return "observing", "recentDrop", "recheck", RULES.upRetryMs end
    return "observing", isInCombat and "inCombat" or "checkingHeadroom", "recheck", RULES.upCheckMs
end

function FsrDecisions.observeRecoveryResult(evidence, origin, result, confirmedStepCount, elapsedMs, lowDurationMs, scoreLog)
    if origin ~= "unlock" then return "ignored", "combatRecovery", "none" end
    if confirmedStepCount == 0 then return "ignored", "noConfirmedStep", "none" end
    if result ~= "full" and result ~= "limit" then return "ignored", "invalidOutcome", "none" end

    local isShortFailure = result == "limit" and elapsedMs >= RULES.recoveryMinMs
        and elapsedMs <= RULES.recoveryMaxMs
    local isMostlyLow = elapsedMs > 0 and lowDurationMs * 100 >= elapsedMs * RULES.recoveryLowPercent
    if isShortFailure then addDowngradeScore(evidence, RULES.shortFailurePoints, scoreLog, "shortFailure") end
    if isMostlyLow then addDowngradeScore(evidence, RULES.mostlyLowPoints, scoreLog, "mostlyLow") end
    if result == "full" then return "met", "restored", "watchRelapse" end
    if isShortFailure or isMostlyLow then return "met", "recoveryScored", "none" end
    return "missed", "recoveryUnscored", "none"
end

function FsrDecisions.observeRelapse(evidence, relapseEvidence, limits, rawFps, scoreLog)
    if not rawFps or rawFps >= limits.relapseFps then
        relapseEvidence.consecutiveLowCount = 0
        return "observing", "lowStreakBroken", "none"
    end
    relapseEvidence.consecutiveLowCount = relapseEvidence.consecutiveLowCount + 1
    if relapseEvidence.consecutiveLowCount >= RULES.relapseLowCount then
        addDowngradeScore(evidence, RULES.relapsePoints, scoreLog, "relapse")
        return "met", "relapseConfirmed", "finishRelapse"
    end
    return "observing", relapseEvidence.consecutiveLowCount == 1 and "firstLow" or "collectingRelapse", "none"
end
