-- Evidence belongs to one detector, lock or recovery. The caller owns its
-- lifetime and the game context; only this module reads or updates its fields.
local Rapo = RAPO_Handheld
local Decisions = {}
Rapo.decisions = Decisions

local RULES = Rapo.rules

function Decisions.createIdleEvidence()
    return { probeTickCount = 0, probeHitCount = 0, exitMissCount = 0 }
end

function Decisions.onIdleChanged(e, phase)
    e.exitMissCount = 0
    if phase == "normal" then e.probeTickCount, e.probeHitCount = 0, 0 end
end

function Decisions.getProbeCounts(e)
    return e.probeTickCount, e.probeHitCount
end

local function isAtIdleCap(rawFps)
    return rawFps >= RULES.capMinFps and rawFps <= RULES.capMaxFps
end

function Decisions.isIdleLongEnough(idleAgeMs)
    return idleAgeMs >= RULES.idleAgeMs
end

function Decisions.shouldStartProbe(idleAgeMs, rawFps)
    if not Decisions.isIdleLongEnough(idleAgeMs) then return false, "tooSoon" end
    if not rawFps then return false, "missingFps" end
    if not isAtIdleCap(rawFps) then return false, "outsideCap" end
    return true, "capHit"
end

function Decisions.observeIdle(e, phase, idleAgeMs, rawFps)
    if not Decisions.isIdleLongEnough(idleAgeMs) then return "ignored", "tooSoon", "none" end
    if not rawFps then return "ignored", "missingFps", "none" end
    if phase == "active" then
        e.exitMissCount = rawFps > RULES.exitAboveFps and e.exitMissCount + 1 or 0
        if e.exitMissCount >= RULES.exitSampleCount then return "met", "capReleased", "returnNormal" end
        return "observing", "exitPending", "none"
    end

    e.probeTickCount = e.probeTickCount + 1
    if isAtIdleCap(rawFps) then e.probeHitCount = e.probeHitCount + 1 end
    -- Each miss consumes one of the finite tolerable misses. The first
    -- impossible vote is therefore outside the cap and safe for resumption.
    if e.probeTickCount - e.probeHitCount > RULES.probeSampleCount - RULES.probeRequiredHits then
        return "missed", "capRejected", "returnNormal"
    end
    if e.probeTickCount < RULES.probeSampleCount then return "observing", "collectingVotes", "none" end
    return "met", "capConfirmed", "enterSaving"
end

function Decisions.createQualityEvidence()
    return { lowFpsDurationMs = 0 }
end

function Decisions.resetRebound(e)
    e.reboundStartedAtMs, e.lastReboundAtMs = nil, nil
end

function Decisions.resetPressure(e)
    e.lowFpsDurationMs = 0
    Decisions.resetRebound(e)
end

-- Count only the span between consecutive fresh readings. A sustained
-- rebound suppresses late locking, but the low mean still controls quality.
local function hasSustainedRebound(e, limits, rawFps, activeNowMs, mainElapsedMs)
    if rawFps < limits.reboundFps then
        Decisions.resetRebound(e)
        return false
    end
    if not e.lastReboundAtMs or e.lastReboundAtMs + mainElapsedMs ~= activeNowMs then
        e.reboundStartedAtMs = activeNowMs
    end
    e.lastReboundAtMs = activeNowMs
    return activeNowMs - e.reboundStartedAtMs >= RULES.lockRecoveryDurationMs
end

function Decisions.observeQuality(e, limits, meanFps, rawFps, activeNowMs, mainElapsedMs)
    local hasRecovered = hasSustainedRebound(e, limits, rawFps, activeNowMs, mainElapsedMs)
    if meanFps < limits.lowFps then
        e.lowFpsDurationMs = e.lowFpsDurationMs + mainElapsedMs
        if e.lowFpsDurationMs < RULES.lockAfterMs then return "met", "belowLow", "lowerQuality" end
        if hasRecovered then return "met", "reboundHeld", "lowerQuality" end
        return "met", "pressureHeld", "enterLock"
    end
    e.lowFpsDurationMs = 0
    -- A strong trailing mean must not raise load into a fresh drop.
    if meanFps >= limits.highFps and rawFps >= limits.ordinaryRaiseFloorFps then
        return "met", "highFps", "raiseQuality"
    end
    return "observing", "neutral", "none"
end

function Decisions.createLockEvidence()
    return { stableDurationMs = 0, hasFloorSample = false }
end

function Decisions.resetFloorEvidence(e)
    e.stableDurationMs, e.hasFloorSample = 0, false
end

function Decisions.hasFloorEvidence(e)
    return e.hasFloorSample
end

function Decisions.observeLock(e, limits, meanFps, mainElapsedMs, isInCombat, hasExpired, unlockMeanFps)
    -- Only early release uses the stability window. The deadline still
    -- asks about pressure in the current, shorter lock window.
    local hasInterval = meanFps and mainElapsedMs > 0
    if hasInterval then
        e.hasFloorSample = true
        e.stableDurationMs = unlockMeanFps and unlockMeanFps >= limits.unlockFps and e.stableDurationMs + mainElapsedMs or 0
    end
    if hasExpired then
        if isInCombat and hasInterval and meanFps < limits.unlockFps then
            return "met", "combatPressure", "renewLock"
        end
        return "met", "periodEnded", "releaseLock"
    end
    -- A pending downgrade may have held a previously earned unlock.
    if e.stableDurationMs >= RULES.unlockStableMs then return "met", "stable", "tryUnlock" end
    if hasInterval then return "observing", "buildingStability", "none" end
    return "ignored", "noInterval", "none"
end

function Decisions.shouldWarnMinimum(limits, meanFps)
    return meanFps ~= nil and meanFps < limits.warningFps
end

function Decisions.shouldRestoreEffect(limits, meanFps)
    return meanFps ~= nil and meanFps >= limits.restoreEffectFps
end

function Decisions.createRecoveryEvidence()
    return {
        elapsedMs = 0, lowDurationMs = 0,
        stepLowMs = 0, consecutiveLowCount = 0, hasSkippedInterval = false,
    }
end

function Decisions.beginRecoveryStep(e)
    e.stepLowMs, e.consecutiveLowCount = 0, 0
    e.hasSkippedInterval = false
end

function Decisions.getRecoveryDurations(e)
    return e.elapsedMs, e.lowDurationMs
end

function Decisions.observeRecovery(e, limits, rawFps, mainElapsedMs, hasStepInterval, isAtMaxView)
    -- One missing interval per step. Alternating gaps and low readings
    -- must not reset the streak forever.
    if not hasStepInterval then
        if e.hasSkippedInterval then return "missed", "repeatedGap", "stopUnknown" end
        e.hasSkippedInterval = true
        e.stepLowMs, e.consecutiveLowCount = 0, 0
        return "observing", "stepGap", "none"
    end
    if isAtMaxView then return "met", "atMaxView", "finishRecovery" end

    -- Only intervals below maximum view enter the recovery ratio.
    e.elapsedMs = e.elapsedMs + mainElapsedMs
    if rawFps < limits.recoveryFps then
        e.lowDurationMs = e.lowDurationMs + mainElapsedMs
        e.consecutiveLowCount = e.consecutiveLowCount + 1
        e.stepLowMs = e.stepLowMs + mainElapsedMs
        if e.stepLowMs >= RULES.recoveryHoldMs and e.consecutiveLowCount >= RULES.recoveryLowCount then
            return "met", "sustainedLow", "stopAtLimit"
        end
        return "observing", "holdingView", "none"
    end
    e.stepLowMs, e.consecutiveLowCount = 0, 0
    return "met", "headroom", "raiseView"
end
