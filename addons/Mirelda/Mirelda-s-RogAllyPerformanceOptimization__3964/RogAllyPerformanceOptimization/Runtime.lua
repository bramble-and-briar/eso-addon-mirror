-- One wakeup, one effective clock and one ordering for all dynamic decisions.
-- Startup, engine readbacks, idle age and passive diagnostics use game time.
local Rapo = RAPO_Handheld
local Output = Rapo.output
local Sampling, Graphics = Rapo.sampling, Rapo.graphics
local Controller, Fsr = Rapo.controller, Rapo.fsr
local Statistics, Diagnostics = Rapo.statistics, Rapo.diagnostics
local Decisions = Rapo.decisions
-- Runtime allocates the only live context; observers read it after activation.
local pauseReasons = { loading = true, ui = false, unfocused = false }
-- A getter, statistics flush or clock read can dispatch a newer event.
-- Count deliveries by source, even when they repeat the published value.
-- Unrelated events must not discard each other's updates.
local eventSerial = { loading = 0, ui = 0, unfocused = 0, combat = 0, region = 0 }
local idle = { state = "normal", lastActivityAtMs = 0, lastActivityReason = "addon-load" }
local idleEvidence = Decisions.createIdleEvidence()
Rapo.pauseReasons, Rapo.idle = pauseReasons, idle
Rapo.lastMainTickAtMs, Rapo.contextRevision = 0, 0
local events = EVENT_MANAGER

local STARTUP_DELAY_MS, MONITOR_DELAY_MS = 1000, 10000
local LOAD_GUARD_MS = 10000
local monitorState = "waiting"
local activeDurationMs, clockAtMs = 0, nil
local nextMainAtMs, probeRemainingMs = Rapo.mainIntervalMs, 0
local lastProbeFrameAtMs
local cyrodiilVisit
local fsrEnvironmentRevision = 0
-- Legacy clients without a region query retain their ordinary policy. A
-- query that exists but has not returned a region yet cannot authorize FSR.
local hasRegionReading = not IsInCyrodiil

local function hasExternalPause()
    return not Rapo.enabled or pauseReasons.loading or pauseReasons.ui or pauseReasons.unfocused
end

function Rapo.isPaused()
    return hasExternalPause() or idle.state ~= "normal"
end

-- The defensive grace period belongs to addon load. Starting monitoring
-- has a separate prerequisite measured from first player activation.
function Rapo.isWithinLoadGuard()
    return GetGameTimeMilliseconds() - Rapo.loadedAtMs < LOAD_GUARD_MS
end

function Rapo.canAdjust()
    -- Reading the clock can dispatch pause/resume synchronously. A matching
    -- final pause flag alone cannot establish that this is still our turn.
    local revision = Rapo.contextRevision
    return monitorState == "running" and not Rapo.isPaused()
        and not Rapo.isWithinLoadGuard() and revision == Rapo.contextRevision
end

-- Settle the previous state before changing a reason. Overlapping reasons
-- cannot charge the same duration twice. The idle detector can still run
-- while it is the sole reason that automatic tuning is suspended.
local function settleClock(nowMs)
    if not clockAtMs then return end
    local elapsedMs = math.max(0, nowMs - clockAtMs)
    clockAtMs = nowMs
    if hasExternalPause() then return end
    if idle.state == "normal" then
        activeDurationMs = activeDurationMs + elapsedMs
    else
        probeRemainingMs = math.max(0, probeRemainingMs - elapsedMs)
    end
end

function Rapo.getActiveTimeMs()
    if not clockAtMs or Rapo.isPaused() then return activeDurationMs end
    -- A synchronous pause event can settle the clock inside the read.
    -- Read the two parts of the settled state together, after that call.
    local nowMs = GetGameTimeMilliseconds()
    return activeDurationMs + math.max(0, nowMs - clockAtMs)
end

function Rapo.getProbeCounts()
    return Decisions.getProbeCounts(idleEvidence)
end

-- A visit suspends FSR only. Its deadline runs on the same effective clock
-- as ordinary tuning. Leaving, even before the deadline, starts a new epoch.
function Rapo.isFsrSuspended()
    return not hasRegionReading or cyrodiilVisit ~= nil
end

-- An unresolved first read suspends FSR but is not a confirmed visit.
function Rapo.isInCyrodiil()
    return cyrodiilVisit ~= nil
end

function Rapo.getFsrEnvironmentRevision()
    return fsrEnvironmentRevision
end

function Rapo.onFsrOverride()
    if cyrodiilVisit and cyrodiilVisit.dueAtMs then
        cyrodiilVisit.dueAtMs = nil
        Output.regionOverrideCancelled("manual")
    end
end

function Rapo.canInitializeFsr()
    return Rapo.enabled and hasRegionReading and (not IsInCyrodiil or not pauseReasons.loading)
end

-- ESO may already report a new region before delivering the activation
-- event. A live check may veto a submission, never start a new visit.
function Rapo.canCommitFsrEnvironment(origin)
    local requiresVisit = origin == "cyrodiil"
    return hasRegionReading and requiresVisit == (cyrodiilVisit ~= nil)
        and (not IsInCyrodiil or (not pauseReasons.loading and IsInCyrodiil() == requiresVisit))
end

local function refreshFsrEnvironment()
    if not IsInCyrodiil or pauseReasons.loading then return end
    local serial, loading = eventSerial.region + 1, eventSerial.loading
    eventSerial.region = serial
    local isInside = IsInCyrodiil()
    if isInside == nil then return end
    local hasChanged = isInside ~= (cyrodiilVisit ~= nil)
    local dueAtMs = hasChanged and isInside and Rapo.getActiveTimeMs() + Rapo.cyrodiilDelayMs
    -- Charge up to the boundary to the old region. Both clocks can
    -- dispatch a newer activation before this read can be committed.
    if hasChanged then Statistics.flush() end
    if serial ~= eventSerial.region or loading ~= eventSerial.loading then return end
    hasRegionReading = true
    if not hasChanged then return end
    local cancelled = cyrodiilVisit and cyrodiilVisit.dueAtMs
    cyrodiilVisit = isInside and { dueAtMs = dueAtMs } or nil
    fsrEnvironmentRevision = fsrEnvironmentRevision + 1
    Rapo.contextRevision = Rapo.contextRevision + 1
    local score, up, down = Fsr.resetEnvironment()
    Sampling.resetFsrSegment()
    Diagnostics.call("reset", Graphics.actual.fsr, "region-changed")
    Output.regionChanged(not not isInside)
    if cancelled then Output.regionOverrideCancelled("left") end
    Fsr.reportReset("regionChanged", score, up, down)
end

local function advanceCyrodiil(visit)
    if not visit.dueAtMs or activeDurationMs < visit.dueAtMs then return end
    if not Graphics.isConfirmed("fsr", Rapo.cyrodiilFsr) then
        local function canCommit()
            return cyrodiilVisit == visit and visit.dueAtMs ~= nil
        end
        local _, submitted = Graphics.request("fsr", Rapo.cyrodiilFsr, "cyrodiil", canCommit)
        if not submitted then return end
    end
    -- A failed preflight can resume. A real engine call consumes the visit's
    -- sole attempt, including API rejection or a delayed readback.
    visit.dueAtMs = nil
end

local function getFsrFrameAtMs()
    return not Rapo.isFsrSuspended() and not Graphics.isPending("fsr") and Graphics.getChangedFrameAtMs("fsr")
end

local function setIdleState(state, canKeepFrame, reason, rawFps)
    if idle.state == state then return end
    Statistics.flush()
    settleClock(GetGameTimeMilliseconds())
    local wasActive = idle.state == "active"
    local probes, hits = Decisions.getProbeCounts(idleEvidence)
    idle.state = state
    Decisions.onIdleChanged(idleEvidence, state)
    -- Only a clean negative probe can finish the main observation.
    -- Other transitions must revoke the frame, including a movement exit.
    if not canKeepFrame then Rapo.contextRevision = Rapo.contextRevision + 1 end
    if state == "active" then
        Sampling.resetHistory(getFsrFrameAtMs())
        local origin, steps = Controller.onEnergySaving()
        Fsr.resetObservations()
        if origin then Output.recoveryInterrupted(origin, "energySaving", steps, false) end
    end
    Output.idleChanged(state, wasActive, Rapo.isInCyrodiil(), reason, rawFps, probes, hits)
end

local function updateIdleDetector(nowMs, rawFps, frameAtMs)
    -- A companion can fight while the player is AFK. Only actual movement
    -- restarts the idle timer. Never use a time-smoothed FPS for the cap.
    local revision, isMoving = Rapo.contextRevision, IsPlayerMoving()
    if revision ~= Rapo.contextRevision then return end
    if isMoving then
        idle.lastActivityAtMs, idle.lastActivityReason = nowMs, "player-moving"
        Sampling.cancelHeldPoints(activeDurationMs)
        setIdleState("normal", false, "playerMoving")
        return
    end
    local idleAgeMs = nowMs - idle.lastActivityAtMs
    if not Sampling.isValidFps(rawFps) then rawFps = nil end
    if idle.state == "normal" then
        if not Decisions.shouldStartProbe(idleAgeMs, rawFps) then return end
        Sampling.removeProbeFrame(frameAtMs)
        setIdleState("probe", false, "capHit", rawFps)
    end
    -- A successful start uses this same frame as the first vote.
    local _, _, action = Decisions.observeIdle(idleEvidence, idle.state, idleAgeMs, rawFps)
    if action == "enterSaving" then
        setIdleState("active", false, "capConfirmed", rawFps)
    elseif action == "returnNormal" then
        local isRejected = idle.state == "probe"
        setIdleState("normal", isRejected, isRejected and "capRejected" or "capReleased", rawFps)
        return isRejected
    end
end

local function setExternalPause(reason, isPaused)
    if pauseReasons[reason] == isPaused then return end
    local serial = eventSerial[reason]
    Statistics.flush()
    local nowMs = GetGameTimeMilliseconds()
    if serial ~= eventSerial[reason] then return end
    settleClock(nowMs)
    pauseReasons[reason] = isPaused
    Rapo.contextRevision = Rapo.contextRevision + 1
    Output.pauseChanged(reason, not not isPaused, not not Rapo.isPaused())
end

local function syncLockWindow()
    local confirmed, floor = Controller.canObserveLock()
    if confirmed then
        Sampling.beginLockWindow(floor)
    else
        Controller.onFloorLost()
        Sampling.suspendLockWindow()
    end
end

-- Every route that reads settings (including a command or a late timer)
-- hands off the same complete snapshot here. No polling or writing inside.
function Rapo.onSettingsPublished()
    -- Leaving a lock may still use its final sample to take the first step.
    -- The main loop closes that segment after the decision has returned.
    if Controller.isLocked() then syncLockWindow() end
end

local function readPause(reason, getter, invert, apply)
    if not getter then return end
    local serial = eventSerial[reason]
    local isPaused = getter()
    if serial ~= eventSerial[reason] then return end
    if invert then isPaused = not isPaused end
    apply(reason, isPaused)
end

local function refreshContext()
    readPause("loading", IsPlayerActivated, true, setExternalPause)
    readPause("ui", IsGameCameraUIModeActive, false, setExternalPause)
    readPause("unfocused", DoesGameHaveFocus, true, setExternalPause)
    refreshFsrEnvironment()
    Graphics.poll()
    Graphics.initializeFsr()
end

local function updateCombat(isInCombat)
    local changed, origin, steps = Controller.onCombatChanged(isInCombat)
    if changed then
        Rapo.contextRevision = Rapo.contextRevision + 1
        syncLockWindow()
        if origin then Output.recoveryInterrupted(origin, "combat", steps, false) end
    end
end

local function refreshCombat()
    local serial = eventSerial.combat
    local isInCombat = IsUnitInCombat("player")
    if serial == eventSerial.combat then updateCombat(isInCombat) end
end

local function processObservation(activeNowMs, isMainDue, resumedFrameAtMs)
    local wasLocked = Controller.isLocked()
    local fps, rawFps, lockElapsedMs, mainElapsedMs, unlockMeanFps
    if not wasLocked or Controller.canObserveLock() then
        local fsrFrameAtMs = getFsrFrameAtMs()
        local maxViewFrameAtMs = Graphics.isConfirmed("view", Rapo.maxView)
            and Graphics.getChangedFrameAtMs("view")
        fps, rawFps, lockElapsedMs, mainElapsedMs, unlockMeanFps =
            Sampling.observe(activeNowMs, isMainDue, maxViewFrameAtMs, fsrFrameAtMs, resumedFrameAtMs)
        if resumedFrameAtMs and not fps then
            Sampling.interruptCoverage(activeNowMs, resumedFrameAtMs)
            return
        end
    end
    -- A frame excluded after a setting change has no new evidence yet.
    -- A genuine invalid FPS observation does reach recovery for cancellation.
    -- A lock still needs its deadline and floor checks without a new frame.
    if isMainDue and (wasLocked or Sampling.isCurrentObservation()) then
        Controller.update(fps, rawFps, activeNowMs, mainElapsedMs or 0, unlockMeanFps)
        syncLockWindow()
    end
    -- A decision above can change the floor, release a lock, or confirm a
    -- different FSR setting. Do not give that new state the old frame.
    if not fps or not Sampling.isCurrentObservation() or not Rapo.canAdjust() then return end
    if wasLocked and Controller.canObserveLock() and lockElapsedMs > 0 then
        local pressureFps = Sampling.getLockPressureFps(fps)
        if pressureFps then Fsr.observeLowFps(pressureFps, lockElapsedMs, rawFps, activeNowMs) end
    end
    if Sampling.isCurrentObservation() and Rapo.canAdjust() then Fsr.update(fps, activeNowMs) end
end

local function processWake()
    Statistics.flush()
    refreshContext()
    local nowMs = GetGameTimeMilliseconds()
    settleClock(nowMs)
    Statistics.reportIfDue()
    if hasExternalPause() then return end

    local isMainDue = activeDurationMs >= nextMainAtMs
    local isDetectorOnly = idle.state ~= "normal"
    local resumedFrameAtMs
    if isDetectorOnly then
        if probeRemainingMs > 0 then return end
    elseif isMainDue then
        -- Retain residual effective time, but never replay missed ticks.
        local periods = 1 + math.floor((activeDurationMs - nextMainAtMs) / Rapo.mainIntervalMs)
        nextMainAtMs = nextMainAtMs + periods * Rapo.mainIntervalMs
    end

    if isDetectorOnly or isMainDue then
        local frameAtMs = Sampling.getFrameAtMs()
        if frameAtMs == lastProbeFrameAtMs then return end
        lastProbeFrameAtMs = frameAtMs
        Rapo.lastMainTickAtMs = nowMs
        local revision, wasProbing = Rapo.contextRevision, idle.state == "probe"
        local isRejected = updateIdleDetector(nowMs, Sampling.readRawFps(), frameAtMs)
        probeRemainingMs = Rapo.mainIntervalMs
        refreshCombat()
        if wasProbing and idle.state == "normal" then
            if isRejected and revision == Rapo.contextRevision then
                -- Service the one deadline that triggered the probe. Active
                -- time stood still. Do not advance the next deadline again.
                isDetectorOnly, isMainDue, resumedFrameAtMs = false, true, frameAtMs
            else
                Sampling.interruptCoverage(activeDurationMs)
            end
        end
    elseif Controller.isLocked() then
        -- The game may expose a new combat state before sending its event.
        -- Bind even the short lock samples to the current confirmed floor.
        refreshCombat()
    end
    -- A real cap, movement or revoked context remains detector-only.
    if isDetectorOnly then return end
    if not Rapo.canAdjust() then
        if resumedFrameAtMs then Sampling.interruptCoverage(activeDurationMs, resumedFrameAtMs) end
        return
    end

    if cyrodiilVisit then
        advanceCyrodiil(cyrodiilVisit)
    else
        Fsr.checkOff(activeDurationMs)
    end
    if not isMainDue and not Sampling.isLockSampleDue(activeDurationMs) then return end
    -- Only a main deadline may start a probe. Until then, do not let a
    -- stationary player's first cap-like lock samples drive an FSR review.
    if not isMainDue and Decisions.isIdleLongEnough(nowMs - idle.lastActivityAtMs) then
        local revision, rawFps = Rapo.contextRevision, Sampling.readRawFps()
        -- Movement also cancels a previous cap-like reading when this
        -- endpoint is missing or has already returned to full frame rate.
        local isMoving = IsPlayerMoving()
        if revision ~= Rapo.contextRevision then return end
        if isMoving then
            idle.lastActivityAtMs, idle.lastActivityReason = nowMs, "player-moving"
            Sampling.cancelHeldPoints(activeDurationMs)
        elseif Sampling.isValidFps(rawFps) and Decisions.shouldStartProbe(nowMs - idle.lastActivityAtMs, rawFps) then
            Sampling.holdLockPoint(activeDurationMs, rawFps, getFsrFrameAtMs())
            return
        end
    end
    processObservation(activeDurationMs, isMainDue, resumedFrameAtMs)
end

-- Resumption can be dispatched synchronously by a game getter or chat hook.
-- Do not spend a main deadline on an unfinished settings snapshot. The outer
-- pass or next registered wake will service any still-due deadline once.
local isWaking = false
local function handleWake()
    if not Rapo.enabled or isWaking or Graphics.isSynchronizing() then return end
    isWaking = true
    local ok, failure = pcall(processWake)
    isWaking = false
    if not ok then error(failure) end
end

local function handlePauseChanged(reason, isPaused)
    eventSerial[reason] = eventSerial[reason] + 1
    local wasPaused = hasExternalPause()
    setExternalPause(reason, isPaused)
    if reason == "loading" then refreshFsrEnvironment() end
    if wasPaused and not hasExternalPause() and monitorState == "running" then
        -- Short active slices can consistently fall between two wakeups.
        -- Resume a due step only after the last overlapping pause has ended.
        handleWake()
    else
        Graphics.poll()
    end
end

local function startMonitoring()
    if monitorState ~= "scheduled" then return end
    monitorState = "running"
    clockAtMs = GetGameTimeMilliseconds()
    refreshContext()
    Statistics.start()
    -- An ESO getter or a chat hook can switch the addon off synchronously.
    if not Rapo.enabled then return end
    events:RegisterForEvent(Rapo.name, EVENT_PLAYER_COMBAT_STATE, function(_, isInCombat)
        local serial = eventSerial.combat + 1
        eventSerial.combat = serial
        Statistics.flush()
        refreshContext()
        if serial == eventSerial.combat then updateCombat(isInCombat) end
    end)
    refreshCombat()
    if not Rapo.enabled then return end
    events:RegisterForUpdate(Rapo.name .. "FPS", Rapo.lockIntervalMs, handleWake)
    Output.monitoringStarted(Rapo.isInCyrodiil())
end

local function handlePlayerDeactivated()
    handlePauseChanged("loading", true)
end

local function handlePlayerActivated()
    -- Publish the edge before a getter can stop us, but arm the timer
    -- only after the initial context and FSR have been resolved.
    local first = monitorState == "waiting"
    if first then monitorState = "scheduled" end
    handlePauseChanged("loading", false)
    readPause("ui", IsGameCameraUIModeActive, false, handlePauseChanged)
    Graphics.initializeFsr()
    if first and Rapo.enabled then zo_callLater(startMonitoring, MONITOR_DELAY_MS) end
end

local function initializeSavedData()
    -- ESO merges defaults into the account before returning the proxy.
    -- Check the fields created by 1.22 before supplying any of them.
    local saved = ZO_SavedVars:NewAccountWide(Rapo.name, 1, nil, {
        fsrEnergyDiagnostics = { schemaVersion = 1, nextId = 1, reports = {} },
    })
    Rapo.isUpgrade = saved.modes ~= nil or saved.stats ~= nil or saved.logs ~= nil
    saved.enabled, saved.periodic = saved.enabled ~= false, saved.periodic ~= false
    Rapo.enabled, Rapo.reloadPending = saved.enabled, false
    if type(saved.logs) ~= "table" then saved.logs = {} end
    if type(saved.modes) ~= "table" then saved.modes = {} end
    local modes = saved.modes
    if not Rapo.profiles[modes.active] then modes.active = "45fps" end
    if not Rapo.profiles[modes.pending] or modes.pending == modes.active then modes.pending = nil end
    Rapo.saved, Rapo.activeMode = saved, modes.active
    Rapo.selectTuning(modes.active)
    Rapo.activeProfile, Rapo.activeThresholds = Rapo.profiles[modes.active], Rapo.thresholds[modes.active]
    Output.initLog()
    Statistics.initialize()
    Diagnostics.call("getStore")
end

-- Disabled sessions keep two passive clock edges only. No sampling or
-- periodic timer is needed to settle playtime at query, reload or logout.
local function registerPlayerEvents()
    local name = Rapo.enabled and Rapo.name or Rapo.name .. "Totals"
    events:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, Rapo.enabled and handlePlayerActivated or Statistics.start)
    events:RegisterForEvent(name, EVENT_PLAYER_DEACTIVATED, Rapo.enabled and handlePlayerDeactivated or Statistics.flush)
end

function Rapo.disable()
    Statistics.flush()
    if not Rapo.enabled or Rapo.reloadPending then return false end
    local hasActivated = monitorState ~= "waiting"
    monitorState = "stopped"
    Rapo.enabled, Rapo.saved.enabled = false, false
    Rapo.contextRevision = Rapo.contextRevision + 1
    Graphics.stop()
    events:UnregisterForUpdate(Rapo.name .. "FPS")
    events:UnregisterForEvent(Rapo.name, EVENT_PLAYER_ACTIVATED)
    events:UnregisterForEvent(Rapo.name, EVENT_PLAYER_DEACTIVATED)
    events:UnregisterForEvent(Rapo.name, EVENT_PLAYER_COMBAT_STATE)
    events:UnregisterForEvent(Rapo.name, EVENT_GAME_CAMERA_UI_MODE_CHANGED)
    events:UnregisterForEvent(Rapo.name, EVENT_GAME_FOCUS_CHANGED)
    if EVENT_INTERFACE_SETTING_CHANGED then
        events:UnregisterForEvent(Rapo.name, EVENT_INTERFACE_SETTING_CHANGED)
    end
    Diagnostics.call("stopObserver")
    registerPlayerEvents()
    if hasActivated then Statistics.start() end
    Output.disabled()
    return true
end

local function reload()
    Statistics.flush()
    ReloadUI()
end

-- The saved profile takes effect in the next Lua instance. Keep this
-- session's controller and statistics on the old mode until it ends.
function Rapo.applySettings(mode, periodic, isReset, scheduleReload)
    if isReset then mode, periodic = "45fps", true end
    if Rapo.reloadPending or not Rapo.profiles[mode] then return false end
    local modes = Rapo.saved.modes
    Rapo.reloadPending = true
    Rapo.saved.enabled, Rapo.saved.periodic = true, periodic
    modes.active, modes.pending = mode, nil
    if scheduleReload then scheduleReload(reload) else reload() end
    return true
end

local function handleAddonLoaded(_, name)
    if name ~= Rapo.name then return end
    events:UnregisterForEvent(Rapo.name, EVENT_ADD_ON_LOADED)
    Rapo.loadedAtMs = GetGameTimeMilliseconds()
    Output.loaded(Rapo.loadedAtMs)
    idle.lastActivityAtMs = Rapo.loadedAtMs
    initializeSavedData()
    registerPlayerEvents()
    if not Rapo.enabled then
        Diagnostics.call("stopObserver")
        return
    end
    events:RegisterForEvent(name, EVENT_GAME_CAMERA_UI_MODE_CHANGED, function()
        readPause("ui", IsGameCameraUIModeActive, false, handlePauseChanged)
    end)
    events:RegisterForEvent(name, EVENT_GAME_FOCUS_CHANGED, function(_, hasFocus)
        handlePauseChanged("unfocused", not hasFocus)
    end)
    if EVENT_INTERFACE_SETTING_CHANGED then
        events:RegisterForEvent(name, EVENT_INTERFACE_SETTING_CHANGED, function(_, system, settingId)
            if system == SETTING_TYPE_GRAPHICS then
                Graphics.poll(settingId)
            end
        end)
    end
    refreshContext()
    Diagnostics.call("reset", Graphics.actual.fsr)
    Diagnostics.call("startObserver")
    zo_callLater(function() Graphics.initialize(Rapo.activeProfile) end, STARTUP_DELAY_MS)
end

events:RegisterForEvent(Rapo.name, EVENT_ADD_ON_LOADED, handleAddonLoaded)
