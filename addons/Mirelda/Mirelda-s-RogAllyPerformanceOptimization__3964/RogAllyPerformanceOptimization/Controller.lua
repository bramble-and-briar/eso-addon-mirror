-- Owns locks, recovery tasks and setting requests. Runtime settles time,
-- polls ESO, and delivers at most one main decision for each fresh frame.
local Rapo = RAPO_Handheld
local Output = Rapo.output
local Graphics, Fsr = Rapo.graphics, Rapo.fsr
local Decisions = Rapo.decisions
local Controller = {}
Rapo.controller = Controller

local lowFpsLock, viewRecovery
local isInCombat = false
local qualityEvidence = Decisions.createQualityEvidence()
local lastViewAdjustmentAtMs, lastEffectAdjustmentAtMs

function Controller.isLocked()
    return lowFpsLock ~= nil
end

-- Runtime can observe a floor change between two 300 ms decisions, even
-- while tuning is paused. The next floor starts a new stability interval.
function Controller.onFloorLost()
    if lowFpsLock then
        Decisions.resetFloorEvidence(lowFpsLock.evidence)
    end
end

local function resetPerformanceEvidence()
    Decisions.resetPressure(qualityEvidence)
    Controller.onFloorLost()
    if lowFpsLock then lowFpsLock.startedAtMs = Rapo.getActiveTimeMs() end
end

function Controller.onEnergySaving()
    local cancelled = viewRecovery
    viewRecovery = nil
    resetPerformanceEvidence()
    if cancelled then return cancelled.origin, cancelled.confirmedStepCount end
end

function Controller.onFsrChanged(origin)
    resetPerformanceEvidence()
    -- Stage 2 may finish either side of the first combat-exit decision.
    -- A zone override also leaves ordinary tasks running. Keep the same
    -- task and confirmed progress, never its old FPS evidence.
    local keepTask = Rapo.isFsrSuspended() or origin == "cyrodiil" or origin == "priorRegion"
        or (origin == "up" and viewRecovery and viewRecovery.origin == "combat")
    local recovery = viewRecovery
    if keepTask and viewRecovery and viewRecovery.viewRevision == Graphics.viewRevision then
        viewRecovery.evidence = Decisions.createRecoveryEvidence()
    else
        viewRecovery = nil
    end
    if recovery then return recovery.origin, recovery.confirmedStepCount, viewRecovery ~= nil end
end

local function queueViewRecovery(origin, fsrEnvironmentRevision)
    Fsr.cancelRelapse()
    Decisions.resetRebound(qualityEvidence)
    viewRecovery = {
        origin = origin, phase = "queued", viewRevision = Graphics.viewRevision,
        fsrEnvironmentRevision = fsrEnvironmentRevision or Rapo.getFsrEnvironmentRevision(),
        confirmedStepCount = 0, evidence = Decisions.createRecoveryEvidence(),
    }
end

local function getViewFloor()
    return isInCombat and Rapo.combatView or Rapo.normalView
end

-- Publish the confirmed floor identity together with the permission.
-- Sampling must not restart on tiny fluctuations of the raw game reading.
-- A live combat read can additionally veto a stale floor before a vote or write.
function Controller.canObserveLock(observedCombat)
    if observedCombat ~= nil and observedCombat ~= isInCombat then return false end
    local floor = getViewFloor()
    if not lowFpsLock or not Graphics.isConfirmed("view", floor) then return false end
    for _, key in ipairs(Rapo.effects) do
        if not Graphics.isConfirmed(key, "0") then return false end
    end
    return true, floor
end

local function enforceMinimumSetting(key, value)
    if Graphics.isPending(key) or Graphics.isConfirmed(key, value) then return end
    local owner = lowFpsLock
    local function canCommit()
        if IsUnitInCombat("player") ~= isInCombat or lowFpsLock ~= owner then return false end
        if key == "view" then return (owner or isInCombat) and value == getViewFloor() end
        return owner ~= nil
    end
    Graphics.request(key, value, "floor", canCommit)
end

local function applyViewFloor()
    enforceMinimumSetting("view", getViewFloor())
    if lowFpsLock then
        for _, key in ipairs(Rapo.effects) do enforceMinimumSetting(key, "0") end
    end
end

function Controller.onCombatChanged(active)
    if isInCombat == active then return end
    isInCombat = active
    Decisions.resetRebound(qualityEvidence)
    local interrupted
    if active then
        interrupted = viewRecovery
        viewRecovery = nil
        Fsr.cancelRelapse()
    elseif not lowFpsLock and not viewRecovery then
        -- An unlock that happened during this fight still owns the next trial.
        queueViewRecovery("combat")
    end
    if lowFpsLock then
        Controller.onFloorLost()
        if Rapo.canAdjust() then applyViewFloor() end
    end
    if interrupted then return true, interrupted.origin, interrupted.confirmedStepCount end
    return true
end

local function reportRecovery(recovery, result, activeNowMs)
    local elapsedMs, lowDurationMs = Decisions.getRecoveryDurations(recovery.evidence)
    -- A trial that started in a different zone can still finish tuning the
    -- view, but cannot award a score or open a new FSR relapse window.
    local eligibility = "crossRegion"
    if recovery.fsrEnvironmentRevision == Rapo.getFsrEnvironmentRevision() then
        eligibility = Rapo.isFsrSuspended() and "suspended" or recovery.origin
        Fsr.handleRecoveryResult(recovery.origin, result, recovery.confirmedStepCount, elapsedMs, lowDurationMs, activeNowMs)
    end
    Output.recoveryEnded(result, elapsedMs, recovery.origin, recovery.confirmedStepCount, lowDurationMs, eligibility)
end

local function enterLock(activeNowMs, failedRecovery, fps, rawFps)
    Rapo.statistics.flush()
    -- A synchronous event during accounting can revoke this observation
    -- and even queue a new combat-exit task. Never overwrite its owner.
    if not Rapo.sampling.isObservationValid() then return end
    if failedRecovery and (viewRecovery ~= failedRecovery or Graphics.viewRevision ~= failedRecovery.viewRevision) then return end
    lowFpsLock = {
        startedAtMs = activeNowMs, evidence = Decisions.createLockEvidence(),
        fsrEnvironmentRevision = Rapo.getFsrEnvironmentRevision(),
    }
    viewRecovery = nil
    Decisions.resetPressure(qualityEvidence)
    local up, combat = Fsr.enterLock(), isInCombat
    -- The failed trial and its quick re-lock are one transition. An engine
    -- event during output cannot undo an already committed lock.
    if failedRecovery then reportRecovery(failedRecovery, "limit", activeNowMs) end
    applyViewFloor()
    Output.lockEntered(failedRecovery and "quickRelock" or "pressureHeld", fps, rawFps, not not combat)
    Fsr.reportReset("lockEntered", 0, up)
end

local function leaveLock(activeNowMs, reason, fps, unlockMeanFps)
    local revision, startedAtMs = Rapo.contextRevision, lowFpsLock.startedAtMs
    local hadObservation = Rapo.sampling.isObservationValid()
    Rapo.statistics.flush()
    -- Expiry is also valid without a frame. Keep such releases possible
    -- while rejecting a revoked observation or restarted lock period.
    if revision ~= Rapo.contextRevision or startedAtMs ~= lowFpsLock.startedAtMs
        or (hadObservation and not Rapo.sampling.isObservationValid()) then return end
    -- No usable floor means there was no minimum-quality experiment.
    local hasEvidence = Decisions.hasFloorEvidence(lowFpsLock.evidence) and Controller.canObserveLock()
    local fsrEnvironmentRevision = lowFpsLock.fsrEnvironmentRevision
    lowFpsLock = nil
    if hasEvidence then queueViewRecovery("unlock", fsrEnvironmentRevision) end
    Output.lockReleased(activeNowMs - startedAtMs, reason, hasEvidence, fps, unlockMeanFps)
    Fsr.leaveLock()
end

local function updateLock(fps, activeNowMs, elapsedMs, unlockMeanFps)
    local thresholds = Rapo.activeThresholds
    local hasFloor = Controller.canObserveLock()
    if not hasFloor then
        local revision = Rapo.contextRevision
        Controller.onFloorLost()
        applyViewFloor()
        if revision ~= Rapo.contextRevision then return end
        -- A floor requested now cannot qualify a preceding observation.
        fps, elapsedMs = nil, 0
    end
    local hasExpired = activeNowMs - lowFpsLock.startedAtMs >= Rapo.unlockLimitMs
    local _, _, action = Decisions.observeLock(lowFpsLock.evidence, thresholds, fps, elapsedMs, isInCombat, hasExpired, unlockMeanFps)
    if action == "renewLock" then
        -- Combat cannot probe a higher view. v1.22 immediately re-locked
        -- here. Renew in place, preserving the in-flight pressure check.
        lowFpsLock.startedAtMs = activeNowMs
        Decisions.resetFloorEvidence(lowFpsLock.evidence)
        Output.lockRenewed(fps, unlockMeanFps)
        return
    end
    if action == "releaseLock" or (action == "tryUnlock" and not Fsr.blocksEarlyUnlock()) then
        leaveLock(activeNowMs, action == "releaseLock" and "periodEnded" or "stable", fps, unlockMeanFps)
        return
    end
    if hasFloor and Decisions.shouldWarnMinimum(thresholds, fps) and Graphics.isConfirmed("fsr", "1") then
        Output.minimumPressure(activeNowMs)
    end
end

local function completeViewRecovery(recovery, result, activeNowMs, rawFps)
    if result == "limit" and recovery.origin == "unlock" then
        enterLock(activeNowMs, recovery, nil, rawFps)
        return
    end
    viewRecovery = nil
    if result == "full" and recovery.origin == "combat" then Decisions.resetPressure(qualityEvidence) end
    reportRecovery(recovery, result, activeNowMs)
end

local function requestNextView(recovery, activeNowMs)
    local targetView = Graphics.getNextView(true)
    if not targetView then
        completeViewRecovery(recovery, "unconfirmed", activeNowMs)
        return
    end
    local function canCommit()
        return not IsUnitInCombat("player") and viewRecovery == recovery and Graphics.viewRevision == recovery.viewRevision
            and Rapo.sampling.isCurrentObservation()
    end
    local contextRevision = Rapo.contextRevision
    local accepted, submitted = Graphics.request("view", targetView, "restore", canCommit)
    -- A setting callback can cancel this task or even queue a different one.
    if viewRecovery ~= recovery then return end
    if Graphics.viewRevision ~= recovery.viewRevision then
        completeViewRecovery(recovery, "interrupted", activeNowMs)
        return
    end
    if not accepted then
        -- A pause or a qualified upgrade invalidates an unsent decision.
        -- Leave the confirmed target intact for the next fresh observation.
        if not submitted and (contextRevision ~= Rapo.contextRevision or not Rapo.sampling.isCurrentObservation()) then
            return
        end
        completeViewRecovery(recovery, "interrupted", activeNowMs)
        return
    end
    recovery.targetView = targetView
    Decisions.beginRecoveryStep(recovery.evidence)
    recovery.isStepConfirmed = Graphics.isConfirmed("view", recovery.targetView)
    if recovery.isStepConfirmed then
        recovery.confirmedStepCount = recovery.confirmedStepCount + 1
    end
end

local function ownsObservation(recovery, evidence)
    return viewRecovery == recovery and recovery.evidence == evidence
        and Graphics.viewRevision == recovery.viewRevision and Rapo.sampling.isObservationValid()
end

-- Each accepted step is strictly uphill on a finite list. Pending writes
-- expire in Graphics. A good interval advances the trial. Sustained lows
-- need both duration and count. Lost evidence can end a step without a score.
local function advanceViewRecovery(rawFps, activeNowMs, elapsedMs)
    local recovery, evidence = viewRecovery, viewRecovery.evidence
    if Graphics.viewRevision ~= recovery.viewRevision then
        completeViewRecovery(recovery, "interrupted", activeNowMs)
        return
    end
    if recovery.phase == "queued" then
        if not rawFps then return end
        recovery.phase = "active"
        Output.recoveryStarted(recovery.origin)
        if not ownsObservation(recovery, evidence) then return end
    elseif not rawFps then
        completeViewRecovery(recovery, "interrupted", activeNowMs)
        return
    end
    if Graphics.isPending("view") then return end
    if not Graphics.actual.view or (recovery.targetView and not Graphics.isConfirmed("view", recovery.targetView)) then
        completeViewRecovery(recovery, "unconfirmed", activeNowMs)
        return
    end
    if not recovery.targetView then
        if Graphics.isConfirmed("view", Rapo.maxView) then
            completeViewRecovery(recovery, "full", activeNowMs)
        else
            requestNextView(recovery, activeNowMs)
        end
        return
    end
    -- Start a delayed step at its first confirmed controller readback.
    -- The preceding interval could include the old setting.
    if not recovery.isStepConfirmed then
        recovery.isStepConfirmed = true
        recovery.confirmedStepCount = recovery.confirmedStepCount + 1
        return
    end
    local hasStepInterval = elapsedMs > 0 and Graphics.getChangedFrameAtMs("view") ~= Rapo.sampling.getFrameAtMs()
    -- Reading the game frame may cancel or replace this task. An upgrade
    -- can also retain the task while replacing only its FPS evidence.
    if not ownsObservation(recovery, evidence) or not Graphics.isConfirmed("view", recovery.targetView) then return end
    local isAtMaxView = hasStepInterval and Graphics.isConfirmed("view", Rapo.maxView)
    local _, _, action = Decisions.observeRecovery(
        evidence, Rapo.activeThresholds, rawFps, elapsedMs, hasStepInterval, isAtMaxView)
    if action == "stopUnknown" then
        completeViewRecovery(recovery, "unknown", activeNowMs)
    elseif action == "finishRecovery" then
        completeViewRecovery(recovery, "full", activeNowMs)
    elseif action == "stopAtLimit" then
        completeViewRecovery(recovery, "limit", activeNowMs, rawFps)
    elseif action == "raiseView" then
        requestNextView(recovery, activeNowMs)
    end
end

-- A failed view change can fall back to effects and vice versa. Both
-- requests belong to one decision, even if the first poll fired an event.
local function getAdjustmentGuard()
    local recovery, viewRevision = viewRecovery, Graphics.viewRevision
    return function()
        return IsUnitInCombat("player") == isInCombat and Rapo.sampling.isCurrentObservation()
            and Rapo.canAdjust() and Rapo.sampling.isObservationValid()
            and not lowFpsLock and viewRecovery == recovery and Graphics.viewRevision == viewRevision
    end
end

local function adjustView(isIncreasing, activeNowMs, canCommit)
    if isInCombat or Graphics.isPending("view") or not canCommit() then return false end
    if lastViewAdjustmentAtMs and activeNowMs - lastViewAdjustmentAtMs < Rapo.viewCooldownMs then return false end
    local targetView = Graphics.getNextView(isIncreasing)
    if targetView and Graphics.request("view", targetView, "ordinary", canCommit) then
        lastViewAdjustmentAtMs = activeNowMs
        return true
    end
    return false
end

local function adjustEffect(isIncreasing, activeNowMs, canCommit)
    if lastEffectAdjustmentAtMs and activeNowMs - lastEffectAdjustmentAtMs < Rapo.effectCooldownMs then return false end
    local target = isIncreasing and "1" or "0"
    for index = 1, #Rapo.effects do
        local key = Rapo.effects[isIncreasing and index or #Rapo.effects - index + 1]
        if Graphics.isPending(key) or not canCommit() then return false end
        if Graphics.actual[key] and Graphics.actual[key] ~= target and Graphics.request(key, target, "ordinary", canCommit) then
            lastEffectAdjustmentAtMs = activeNowMs
            return true
        end
    end
    return false
end

local function updateOrdinary(fps, rawFps, activeNowMs, elapsedMs)
    local _, _, action = Decisions.observeQuality(
        qualityEvidence, Rapo.activeThresholds, fps, rawFps, activeNowMs, elapsedMs)
    if action == "enterLock" then
        enterLock(activeNowMs, nil, fps, rawFps)
        return
    end
    local canCommit = getAdjustmentGuard()
    if isInCombat then applyViewFloor() end
    if action == "lowerQuality" then
        if not adjustView(false, activeNowMs, canCommit) then adjustEffect(false, activeNowMs, canCommit) end
    elseif action == "raiseQuality" then
        if not adjustEffect(true, activeNowMs, canCommit) then adjustView(true, activeNowMs, canCommit) end
    end
    if not isInCombat and canCommit() then Fsr.observeHighFps(elapsedMs) end
end

function Controller.update(fps, rawFps, activeNowMs, elapsedMs, unlockMeanFps)
    if not Rapo.canAdjust() then return end
    local wasLocked = lowFpsLock ~= nil
    if (not wasLocked or fps) and not Rapo.sampling.isObservationValid() then return end
    if wasLocked then
        updateLock(fps, activeNowMs, elapsedMs, unlockMeanFps)
        if lowFpsLock or isInCombat or not viewRecovery or not Rapo.sampling.isObservationValid() then return end
    end
    if viewRecovery and not isInCombat then
        local canCommit = wasLocked and Decisions.shouldRestoreEffect(Rapo.activeThresholds, fps) and getAdjustmentGuard()
        advanceViewRecovery(rawFps, activeNowMs, elapsedMs)
        -- Only the recovery can move the view on a high-FPS release.
        if canCommit then adjustEffect(true, activeNowMs, canCommit) end
    else
        Fsr.observeRelapse(elapsedMs > 0 and rawFps or nil, activeNowMs)
        if fps and rawFps and elapsedMs > 0 and Rapo.sampling.isObservationValid() then
            updateOrdinary(fps, rawFps, activeNowMs, elapsedMs)
        else
            Decisions.resetRebound(qualityEvidence)
        end
    end
end
