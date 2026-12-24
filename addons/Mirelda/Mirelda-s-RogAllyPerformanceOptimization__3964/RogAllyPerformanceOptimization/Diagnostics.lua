-- Passive evidence only. The controller never depends on a report or a
-- return value. Publish the module after its entire interface is ready.
local Rapo = RAPO_Handheld
local Graphics = Rapo.graphics
local Sampling = Rapo.sampling
local Diagnostics = {}
local Output = Rapo.output

local DIAGNOSTIC_POLICY = {
    sampleIntervalMs = 300,
    sampleCapacity = 36,
    preWindowMs = 3000,
    readbackTimeoutMs = 1500,
    settleMs = 1500,
    postWindowMs = 3000,
    decisionGraceMs = 600,
    minSampleCount = 8,
    minFps = 27,
    maxFps = 33,
    minHitRatio = 0.80,
    maxAverageGainFps = 1.0,
    chainWindowMs = 90000,
    reportLimit = 20,
    listPageSize = 10,
    restartDelayMs = 1500,
}

local observer = {
    isEnabled = true,
    isStarted = false,
    hasRestarted = false,
    sampleAtMs = {},
    sampleFps = {},
    sampleCount = 0,
    nextSlot = 1,
    revision = 0,
    contextRevision = 0,
}

-- Legacy entries are read-only. In particular, never repair a missing field
-- in a player's report just to display it or allocate the next ID.
local function reportValue(record, field)
    if type(record) ~= "table" then return nil end
    local value = record[field]
    local kind = type(value)
    if kind == "number" or kind == "string" or kind == "boolean" then return value end
    return nil
end

local function reportId(value)
    local id = tonumber(value)
    if id and id >= 1 and id % 1 == 0 and id + 1 > id then return id end
end

function Diagnostics:getStore()
    if not Rapo.saved then return nil end
    local store = Rapo.saved.fsrEnergyDiagnostics
    if type(store) ~= "table" then
        store = {schemaVersion = 1}
        Rapo.saved.fsrEnergyDiagnostics = store
    end

    -- ESO can supply nextId=1 even when loading a nonempty legacy account.
    -- Scan on load, query and save only. Deletion never lowers the high-water mark.
    store.reports = type(store.reports) == "table" and store.reports or {}
    local nextId = reportId(store.nextId) or 1
    for _, report in pairs(store.reports) do
        nextId = math.max(nextId, (reportId(reportValue(report, "id")) or 0) + 1)
    end
    store.nextId = nextId
    -- Older builds had no limit. Allocate IDs before pruning, even if a
    -- legacy entry with the highest ID is outside the retained tail.
    local extra = #store.reports - DIAGNOSTIC_POLICY.reportLimit
    if extra > 0 then
        local recent = {}
        for i = 1, DIAGNOSTIC_POLICY.reportLimit do recent[i] = store.reports[extra + i] end
        store.reports = recent
    end
    return store
end

function Diagnostics:findReport(id, store)
    store = store or self:getStore()
    id = reportId(id)
    if not store or not id then return end
    for index, report in ipairs(store.reports) do
        if reportId(reportValue(report, "id")) == id then return report, index end
    end
end

-- A live observation is itself one of the last two session attempts.
-- Closing it leaves the reason and available evidence visible to /rapo diag why.
local attempts = {}
local function closeAttempt(reason, id)
    local pending = observer.pending
    if pending then pending.reason, pending.reportId = reason, id end
    observer.pending, observer.chain = nil, nil
end

local function outputAttempts()
    if #attempts == 0 then Output.diagnosticReply("noAttempts") end
    for _, row in ipairs(attempts) do
        local pre, post = row.preStats, row.postStats
        Output.diagnosticAttempt(row.fromCode, row.toCode, row.reason, row.reportId,
            pre and pre.hitCount, pre and pre.sampleCount, pre and pre.averageFps,
            post and post.hitCount, post and post.sampleCount, post and post.averageFps,
            row.readbackDelayMs, row.startedAtMs)
    end
    if not observer.isEnabled and observer.errorPhase then
        Output.diagnosticReply("disabled", observer.errorPhase, observer.error)
    end
end

-- Only a new segment invalidates the ring. Short windows and a real FPS gain
-- close the attempt without erasing usable samples at the confirmed setting.
local function startSegment(actualCode)
    observer.sampleCount, observer.nextSlot = 0, 1
    observer.lastFrameAtMs, observer.lastObservedFsrCode = nil, actualCode
    observer.revision = observer.revision + 1
end

function Diagnostics:reset(actualCode, reason)
    closeAttempt(reason or "FSR-changed")
    observer.contextRevision = Rapo.contextRevision
    startSegment(actualCode)
end

function Diagnostics:isBlocked()
    local pause = Rapo.pauseReasons
    if pause.loading then return true, "loading" end
    if pause.ui then return true, "ui" end
    if pause.unfocused then return true, "unfocused" end
    if Rapo.idle.state ~= "normal" then return true, "energy-detector" end
    if IsUnitInCombat("player") then return true, "combat" end
    if IsPlayerActivated and not IsPlayerActivated() then return true, "loading" end
    if IsGameCameraUIModeActive and IsGameCameraUIModeActive() then return true, "ui" end
    if DoesGameHaveFocus and not DoesGameHaveFocus() then return true, "unfocused" end
    return false
end

function Diagnostics:recordSample(nowMs, fps, frameMs)
    if not Sampling.isValidFps(fps) then return end
    frameMs = frameMs or Sampling.getFrameAtMs()
    if frameMs == observer.lastFrameAtMs then return end
    observer.lastFrameAtMs = frameMs
    local slot = observer.nextSlot
    observer.sampleAtMs[slot], observer.sampleFps[slot] = nowMs, fps
    observer.sampleCount = math.max(slot, observer.sampleCount)
    observer.nextSlot = (slot % DIAGNOSTIC_POLICY.sampleCapacity) + 1
end

function Diagnostics:calculateWindow(startAtMs, endAtMs)
    local sampleCount, hitCount, total = 0, 0, 0

    for i = 1, observer.sampleCount do
        local sampleAtMs = observer.sampleAtMs[i]
        local fps = observer.sampleFps[i]
        if sampleAtMs and fps and sampleAtMs >= startAtMs and sampleAtMs < endAtMs then
            sampleCount = sampleCount + 1
            total = total + fps
            if fps >= DIAGNOSTIC_POLICY.minFps and fps <= DIAGNOSTIC_POLICY.maxFps then
                hitCount = hitCount + 1
            end
        end
    end

    return {
        sampleCount = sampleCount,
        hitCount = hitCount,
        averageFps = sampleCount > 0 and (total / sampleCount) or 0,
    }
end

function Diagnostics:isStable(stats)
    return stats.sampleCount >= DIAGNOSTIC_POLICY.minSampleCount
        and (stats.hitCount / stats.sampleCount) >= DIAGNOSTIC_POLICY.minHitRatio
        and stats.averageFps >= DIAGNOSTIC_POLICY.minFps
        and stats.averageFps <= DIAGNOSTIC_POLICY.maxFps
end

function Diagnostics:captureEvidence(nowMs)
    local probeTicks, probeHits = Rapo.getProbeCounts()
    local inCombat = IsUnitInCombat("player")
    return {
        idleAgeMs = nowMs - Rapo.idle.lastActivityAtMs,
        activityReason = Rapo.idle.lastActivityReason,
        mainTickAgeMs = Rapo.lastMainTickAtMs > 0
            and (nowMs - Rapo.lastMainTickAtMs) or -1,
        detectorState = Rapo.idle.state,
        probeTicks = probeTicks,
        probeHits = probeHits,
        activeFlag = Rapo.idle.state == "active",
        pauseFlags = (Rapo.pauseReasons.loading and "1" or "0")
            .. (Rapo.pauseReasons.ui and "1" or "0")
            .. (Rapo.pauseReasons.unfocused and "1" or "0")
            .. (Rapo.idle.state == "probe" and "1" or "0")
            .. (Rapo.idle.state == "active" and "1" or "0")
            .. (inCombat and "1" or "0"),
    }, inCombat
end

function Diagnostics:beginDowngrade(oldCode, newCode, nowMs)
    local from, to = tonumber(oldCode), tonumber(newCode)
    if not observer.isEnabled or not from or not to or to < 1 or to >= from then return end
    if observer.pending then self:update(nowMs) end

    local revision, previous = observer.revision, observer.pending
    -- Keep the failure visible in "why" even if a getter throws before admission.
    local attempt = { startedAtMs = nowMs, fromCode = oldCode, toCode = newCode, reason = "disabled" }
    attempts[2], attempts[1] = attempts[1], attempt
    local actualCode = Graphics.readFsr()
    local blocked, reason = self:isBlocked()
    local pre = self:calculateWindow(nowMs - DIAGNOSTIC_POLICY.preWindowMs, nowMs)
    attempt.preStats = pre
    local evidence, inCombat
    if not blocked and self:isStable(pre) then evidence, inCombat = self:captureEvidence(nowMs) end

    -- A nested setting callback owns any replacement. Never retire it here.
    if revision ~= observer.revision or previous ~= observer.pending or attempts[1] ~= attempt then
        attempt.reason = "context-changed"
        return
    end
    if previous or blocked or inCombat or observer.contextRevision ~= Rapo.contextRevision
        or actualCode ~= oldCode or observer.lastObservedFsrCode ~= oldCode then
        attempt.reason = previous and "overlap" or reason or (inCombat and "combat")
            or (observer.contextRevision ~= Rapo.contextRevision and "context-changed" or "FSR-changed")
        self:reset(actualCode, attempt.reason)
        return
    end
    if not evidence then
        attempt.reason = pre.sampleCount < DIAGNOSTIC_POLICY.minSampleCount and "short-pre" or "unstable-pre"
        observer.chain = nil
        return
    end
    attempt.reason = "readback"
    attempt.switchEvidence = evidence
    attempt.readbackDeadlineAtMs = nowMs + DIAGNOSTIC_POLICY.readbackTimeoutMs
    observer.pending = attempt
    return attempt
end

function Diagnostics:confirmReadback(pending, nowMs)
    pending.readbackDelayMs = nowMs - pending.startedAtMs
    pending.reason = "settling/post"
    pending.confirmedAtMs = nowMs
    pending.settleEndAtMs = nowMs + DIAGNOSTIC_POLICY.settleMs
    pending.postEndAtMs = pending.settleEndAtMs + DIAGNOSTIC_POLICY.postWindowMs
    pending.decisionDeadlineAtMs = pending.postEndAtMs + DIAGNOSTIC_POLICY.decisionGraceMs
    startSegment(pending.toCode)
end

-- Eventless writes can land between polls, including exactly at the deadline.
function Diagnostics:armDeadline(observation)
    if observation ~= observer.pending or observation.confirmedAtMs then return end
    zo_callLater(function()
        if observation == observer.pending and not observation.confirmedAtMs then
            Diagnostics.call("observeReadback", observation.toCode)
        end
    end, math.max(0, observation.readbackDeadlineAtMs - GetGameTimeMilliseconds()))
end

-- Both notifications and the deadline use the same independent FSR read
-- as the observer. They cannot create FPS samples or authorize a switch.
function Diagnostics:observeReadback(code)
    local pending = observer.pending
    if not pending or pending.confirmedAtMs or pending.toCode ~= code then return end
    local nowMs = GetGameTimeMilliseconds()
    if observer.pending == pending and not pending.confirmedAtMs then self:update(nowMs) end
end

local function reportStamp()
    local date = GetDate and tostring(GetDate()) or "unknown-date"
    local time = GetTimeString and tostring(GetTimeString()) or "unknown-time"
    return date:gsub("^(%d%d%d%d)(%d%d)(%d%d)$", "%1-%2-%3") .. " " .. time
end

function Diagnostics:saveReport(pending, nowMs)
    -- Finish all engine queries before committing. Even a date or world name
    -- lookup can synchronously revoke this observation.
    local after, inCombat = self:captureEvidence(nowMs)
    local stamp = reportStamp()
    local world = GetWorldName and tostring(GetWorldName()) or "unknown"
    local blocked, reason = self:isBlocked()
    local actualCode = Graphics.readFsr()
    local store = self:getStore()
    if pending ~= observer.pending then return end
    if not store or blocked or inCombat or observer.contextRevision ~= Rapo.contextRevision
        or actualCode ~= pending.toCode then
        self:reset(actualCode, reason or (inCombat and "combat") or "final-readback")
        return
    end

    local pre, post = pending.preStats, pending.postStats
    local event = {
        fromCode = pending.fromCode, toCode = pending.toCode, actualCode = actualCode,
        preAverage = pre.averageFps, preHits = pre.hitCount, preSamples = pre.sampleCount,
        postAverage = post.averageFps, postHits = post.hitCount, postSamples = post.sampleCount,
        switch = pending.switchEvidence, after = after,
    }

    local chain, report = observer.chain, store.reports[#store.reports]
    if chain and chain.report == report and chain.toCode == pending.fromCode
        and nowMs - chain.completedAtMs <= DIAGNOSTIC_POLICY.chainWindowMs then
        table.insert(report.events, event)
        report.confidence = "high"
    else
        report = {
            schema = "fsr-cap-v1", id = store.nextId, stamp = stamp, world = world,
            mode = Rapo.activeMode, status = "mismatch", confidence = "possible", events = {event},
        }
        store.nextId = store.nextId + 1
        table.insert(store.reports, report)
        if #store.reports > DIAGNOSTIC_POLICY.reportLimit then table.remove(store.reports, 1) end
    end

    closeAttempt("saved", report.id)
    observer.chain = { report = report, completedAtMs = nowMs, toCode = pending.toCode }
    Output.diagnosticSaved(report.id, store.nextId - 1, pending.fromCode, pending.toCode,
        pre.averageFps, post.averageFps, report.confidence)
end

function Diagnostics:update(nowMs, rawFps)
    if not observer.isEnabled then return end
    local revision, pending, context = observer.revision, observer.pending, Rapo.contextRevision
    local blocked, reason = self:isBlocked()
    if not blocked and not nowMs then
        nowMs, rawFps = GetGameTimeMilliseconds(), Sampling.readRawFps()
    end
    local actualCode = not blocked and Graphics.readFsr() or nil
    local frameMs = actualCode and rawFps and Sampling.getFrameAtMs()
    if revision ~= observer.revision or pending ~= observer.pending then return end

    if observer.contextRevision ~= Rapo.contextRevision
        or (blocked and (pending or observer.chain or observer.sampleCount > 0)) then
        self:reset(actualCode, reason or "context-changed")
        pending = nil
    end
    if blocked or context ~= Rapo.contextRevision then return end

    if pending and not pending.confirmedAtMs then
        if nowMs > pending.readbackDeadlineAtMs then
            self:reset(actualCode, "readback-deadline")
        elseif actualCode == pending.toCode then
            self:confirmReadback(pending, nowMs)
        elseif actualCode and actualCode ~= pending.fromCode then
            self:reset(actualCode)
        end
        return
    end

    -- Unknown FSR contributes no vote. Preserve the last known code to detect
    -- a different setting when reads resume. Never stretch the fixed windows.
    if actualCode then
        if observer.lastObservedFsrCode and actualCode ~= observer.lastObservedFsrCode then
            self:reset(actualCode)
            return
        end
        observer.lastObservedFsrCode = actualCode
        self:recordSample(nowMs, rawFps, frameMs)
    end
    if not pending or nowMs < pending.postEndAtMs then return end

    if not pending.postStats then
        local post = self:calculateWindow(pending.settleEndAtMs, pending.postEndAtMs)
        pending.postStats = post
        if not self:isStable(post) then
            closeAttempt(post.sampleCount < DIAGNOSTIC_POLICY.minSampleCount and "short-post" or "unstable-post")
            return
        end
        if post.averageFps - pending.preStats.averageFps > DIAGNOSTIC_POLICY.maxAverageGainFps then
            closeAttempt("gain-over-limit")
            return
        end
    end

    -- Wait for one main pass or the bounded grace period. The endpoint and
    -- the report still require a confirmed reading at the new setting.
    if nowMs >= pending.decisionDeadlineAtMs
        or (actualCode and Rapo.lastMainTickAtMs >= pending.postEndAtMs) then
        self:saveReport(pending, nowMs)
    end
end

function Diagnostics:runObserver()
    self:update()
end

function Diagnostics:stopObserver()
    observer.isEnabled, observer.isStarted = false, false
    observer.errorPhase, observer.error = nil, nil
    closeAttempt("disabled")
    startSegment(nil)
    EVENT_MANAGER:UnregisterForUpdate(Rapo.name .. "EnergyDiag")
end

function Diagnostics:disable(phase, err)
    self:stopObserver()
    observer.errorPhase, observer.error = phase, type(err) == "string" and err or type(err)
    Output.diagnosticStopped(observer.errorPhase, observer.error)
end

function Diagnostics:startObserver()
    if observer.isStarted or not observer.isEnabled then return end
    observer.isStarted = true
    EVENT_MANAGER:RegisterForUpdate(Rapo.name .. "EnergyDiag", DIAGNOSTIC_POLICY.sampleIntervalMs, function()
        Diagnostics.call("runObserver")
    end)
    Output.diagnosticStarted()
end

-- Keep this order aligned with Output.diagnosticEvent: identity, frame
-- windows, then the same eight facts at switch and after observation.
local function sendDiagnosticEvent(id, maxId, sequence, event)
    local switch = type(event) == "table" and event.switch
    local after = type(event) == "table" and event.after
    Output.diagnosticEvent(id, maxId, sequence, reportValue(event, "fromCode"), reportValue(event, "toCode"),
        reportValue(event, "preAverage"), reportValue(event, "preHits"), reportValue(event, "preSamples"),
        reportValue(event, "postAverage"), reportValue(event, "postHits"), reportValue(event, "postSamples"),
        reportValue(switch, "idleAgeMs"), reportValue(switch, "activityReason"),
        reportValue(switch, "mainTickAgeMs"), reportValue(switch, "detectorState"),
        reportValue(switch, "probeHits"), reportValue(switch, "probeTicks"),
        reportValue(switch, "activeFlag"), reportValue(switch, "pauseFlags"),
        reportValue(after, "idleAgeMs"), reportValue(after, "activityReason"),
        reportValue(after, "mainTickAgeMs"), reportValue(after, "detectorState"),
        reportValue(after, "probeHits"), reportValue(after, "probeTicks"),
        reportValue(after, "activeFlag"), reportValue(after, "pauseFlags"))
end

function Diagnostics:output(arguments)
    local store = self:getStore()
    if not store then
        Output.diagnosticReply("unavailable")
        return
    end

    arguments = (arguments or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local command, value = arguments:match("^(%S+)%s*(.-)$")
    command = command and command:lower() or ""

    if command == "why" then
        outputAttempts()
        return
    end
    if command == "" then
        local phase = "waiting"
        if observer.isEnabled and observer.isStarted then
            phase = "watching"
            local pending = observer.pending
            if pending then
                local nowMs = GetGameTimeMilliseconds()
                if not pending.confirmedAtMs then
                    phase = "readback"
                else
                    phase = nowMs < pending.settleEndAtMs and "settling" or "post"
                end
            end
        elseif not observer.isEnabled then
            phase = "disabled"
        end

        local latest = store.reports[#store.reports]
        Output.diagnosticStatus(observer.isEnabled and observer.isStarted, phase, #store.reports,
            reportValue(latest, "id"), latest and store.nextId - 1,
            reportValue(latest, "stamp"), reportValue(latest, "confidence"))
        return
    end

    if command == "list" then
        if #store.reports == 0 then
            Output.diagnosticReply("empty")
            return
        end

        local page = tonumber(value) or 1
        local totalPages = math.ceil(#store.reports / DIAGNOSTIC_POLICY.listPageSize)
        if page < 1 or page > totalPages or page ~= math.floor(page) then
            Output.diagnosticReply("invalidPage", value, totalPages)
            return
        end

        -- A chat hook can clear reports between any two rows. End the
        -- original query when its page is no longer the same selection.
        local reports = store.reports
        local count, maxId = #reports, store.nextId - 1
        local first = count - ((page - 1) * DIAGNOSTIC_POLICY.listPageSize)
        local last = math.max(1, first - DIAGNOSTIC_POLICY.listPageSize + 1)
        Output.diagnosticReply("page", page, totalPages)
        for index = first, last, -1 do
            if reports ~= store.reports or #reports ~= count or store.nextId ~= maxId + 1 then return end
            local report = reports[index]
            Output.diagnosticEntry(reportValue(report, "id"), maxId, reportValue(report, "stamp"))
        end
        return
    end

    if command == "show" then
        local report, index = self:findReport(value, store)
        if not report then
            Output.diagnosticReply("unknownId")
            return
        end

        local id, maxId = reportValue(report, "id"), store.nextId - 1
        local events = type(report.events) == "table" and report.events or {}
        Output.diagnosticSummary(id, maxId, reportValue(report, "stamp"), reportValue(report, "status"),
            reportValue(report, "confidence"), reportValue(report, "mode"), #events)
        for sequence, event in ipairs(events) do
            if store.reports[index] ~= report then return end
            sendDiagnosticEvent(id, maxId, sequence, event)
        end
        return
    end

    if command == "clear" then
        if value == "all" then
            store.reports = {}
            observer.chain = nil
            Output.diagnosticReply("clearedAll")
            return
        end

        local report, index = self:findReport(value, store)
        if not report then
            Output.diagnosticReply("unknownId")
            return
        end

        table.remove(store.reports, index)
        if observer.chain and observer.chain.report == report then
            observer.chain = nil
        end
        Output.diagnosticCleared(reportValue(report, "id"), store.nextId - 1)
        return
    end

    Output.diagnosticReply("usage")
end

-- Commands cannot disable the observer. A transient runtime failure gets
-- one clean restart per load. Persistent faults stay isolated without polling.
function Diagnostics.call(method, ...)
    -- An explicit stop also revokes any outstanding fault recovery.
    if not observer.isEnabled and method ~= "output" and method ~= "stopObserver" then return end
    local ok, result = pcall(Diagnostics[method], Diagnostics, ...)
    if ok then return result end
    if method == "output" then return end
    local canRestart = observer.isStarted and not observer.hasRestarted and method ~= "startObserver"
    local revision = observer.revision
    pcall(Diagnostics.disable, Diagnostics, method, result)
    if canRestart and observer.revision == revision + 1 then
        observer.hasRestarted = true
        revision = observer.revision
        pcall(zo_callLater, function()
            if revision ~= observer.revision then return end
            observer.isEnabled = true
            Diagnostics.call("startObserver")
        end, DIAGNOSTIC_POLICY.restartDelayMs)
    end
end

Rapo.diagnostics = Diagnostics
