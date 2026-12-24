-- Sole owner of video writes. Wall-clock readback and retry limits keep
-- running while adjustment is paused. Requests never substitute for readings.
local Rapo = RAPO_Handheld
local Sampling = Rapo.sampling
local Output = Rapo.output
local Graphics = { actual = {}, viewRevision = 0 }
Rapo.graphics = Graphics

local READBACK_TIMEOUT_MS = 1000
local RETRY_COOLDOWN_MS = 3000
local STARTUP_AUDIT_DELAY_MS = 1000
local MAX_POLL_PASSES = 3
local VIEW_EPSILON = 0.00001
local viewRange = Rapo.viewRange
local settingKeys = { "fsr", "view" }
for _, key in ipairs(Rapo.effects) do settingKeys[#settingKeys + 1] = key end
local settingIds = {
    fsr = GRAPHICS_SETTING_FSR_MODE,
    view = GRAPHICS_SETTING_VIEW_DISTANCE,
    GOD_RAYS = GRAPHICS_SETTING_GOD_RAYS,
    DISTORTION = GRAPHICS_SETTING_DISTORTION,
    SHOW_ADDITIONAL_ALLY_EFFECTS = GRAPHICS_SETTING_SHOW_ADDITIONAL_ALLY_EFFECTS,
}
-- Only these internal codes are stable across clients and saved statistics.
local nativeFsrByCode = {
    ["0"] = tostring(FSR_MODE_OFF or 0),
    ["1"] = tostring(FSR_MODE_PERFORMANCE or 1),
    ["2"] = tostring(FSR_MODE_BALANCED or 2),
    ["3"] = tostring(FSR_MODE_QUALITY or 3),
    ["4"] = tostring(FSR_MODE_ULTRA_QUALITY or 4),
}
local fsrCodeByNative = {}
for code, value in pairs(nativeFsrByCode) do fsrCodeByNative[value] = code end

local pendingWrites, retryAtMs, lastFailure = {}, {}, {}
local lastValidValues, changedFrameAtMs = {}, {}
local expiredFsrWrite
local isWriting, isPolling, isRefreshPending = false, false, false
local startupTargets = {}
local startupFsrPending = false

-- A readback timer owns its request object only while it occupies the
-- same slot. Revoking the slots cannot undo an already submitted ESO call.
function Graphics.stop()
    pendingWrites = {}
    startupFsrPending = false
end

-- A level can be reported a few float units above or below its write.
-- Compare both readings to the same two-decimal level. Pairwise tolerance
-- alone is not transitive. Off-grid values and actual readings stay exact.
local function getViewIdentity(value)
    local level = math.floor(value * 100 + 0.5) / 100
    if math.abs(value - level) < VIEW_EPSILON then return level end
    return value
end

local function areValuesEqual(key, actual, expected)
    if actual == expected then return true end
    return key == "view" and actual ~= nil and expected ~= nil
        and getViewIdentity(actual) == getViewIdentity(expected)
end

local function readSetting(key)
    local success, value
    if settingIds[key] and SETTING_TYPE_GRAPHICS then
        success, value = pcall(GetSetting, SETTING_TYPE_GRAPHICS, settingIds[key])
    elseif key ~= "fsr" and key ~= "view" then
        success, value = pcall(GetCVar, key)
    end
    if not success then return nil end
    if key == "view" then
        local distance = tonumber(value)
        if distance and distance >= viewRange.minValue - VIEW_EPSILON
            and distance <= viewRange.maxValue + VIEW_EPSILON then return distance end
    elseif key == "fsr" then
        return fsrCodeByNative[tostring(value)]
    elseif value == true or value == "true" or value == "1" or value == 1 then
        return "1"
    elseif value == false or value == "false" or value == "0" or value == 0 then
        return "0"
    end
end

function Graphics.readFsr()
    return readSetting("fsr")
end

function Graphics.isPending(key)
    return pendingWrites[key] ~= nil
end

-- An old rejected write can still own a retry hold when the client starts
-- a new Off episode. Defer its one attempt until a submission is possible.
local function isSlotOpen(key)
    return Rapo.enabled and not isWriting and not isPolling and not isRefreshPending and not pendingWrites[key]
end

local function isRetryDue(key)
    return GetGameTimeMilliseconds() >= (retryAtMs[key] or 0)
end

function Graphics.canSubmit(key)
    return isSlotOpen(key) and isRetryDue(key) and isSlotOpen(key)
end

function Graphics.isConfirmed(key, expected)
    return expected ~= nil and not pendingWrites[key] and areValuesEqual(key, Graphics.actual[key], expected)
end

function Graphics.getChangedFrameAtMs(key)
    return Graphics.actual[key] ~= nil and changedFrameAtMs[key] or nil
end

local function rejectWrite(key, request, reason)
    pendingWrites[key] = nil
    retryAtMs[key] = GetGameTimeMilliseconds() + RETRY_COOLDOWN_MS
    lastFailure[key] = { reason = reason, target = request.target }
    if key == "view" then Graphics.viewRevision = Graphics.viewRevision + 1 end
    -- The engine can still apply an accepted call after an intervening
    -- override. Remember its target for attribution only, never for retries.
    if key == "fsr" and reason ~= "API error" then expiredFsrWrite = request end
end

-- ESO may confirm a submitted change after a region transition. Always
-- publish the actual value, never the former visit's decision authority.
local function getRequestOrigin(request)
    if request.fsrEnvironmentRevision and request.fsrEnvironmentRevision ~= Rapo.getFsrEnvironmentRevision() then
        return "priorRegion"
    end
    return request.origin
end

local function isDowngrade(origin)
    return origin == "down" or origin == "emergency"
end

local function reportRejection(key, request, reason)
    if key == "fsr" and isDowngrade(getRequestOrigin(request)) and reason ~= "no confirmation" then
        Rapo.diagnostics.call("reset", Graphics.actual.fsr, "write-" .. reason)
    end
    Output.settingRejected(key, reason, request.target, getRequestOrigin(request))
end

local function observeFsrChange(previous, code, request, nowMs)
    local isLate = expiredFsrWrite ~= nil and expiredFsrWrite.target == code
        and nowMs < retryAtMs.fsr
    local source = request or (isLate and expiredFsrWrite)
    if isLate then expiredFsrWrite = nil end
    if not source then Rapo.onFsrOverride() end
    if source and isDowngrade(getRequestOrigin(source)) then
        Rapo.diagnostics.call("observeReadback", code)
    else
        Rapo.diagnostics.call("reset", code)
    end
    -- A late match updates the actual baseline as an external change. It
    -- cannot restore an expired automatic switch or its emergency privilege.
    local origin = source and getRequestOrigin(source)
    if isLate and origin ~= "priorRegion" then origin = "external" end
    Rapo.fsr.onSettingChanged(previous, code, origin or "external", isLate)
end

local function observeSetting(key, value, nowMs, frameAtMs)
    local request = pendingWrites[key]
    local reason, origin
    if request then
        if value ~= nil and not areValuesEqual(key, value, request.from)
            and not areValuesEqual(key, value, request.target) then
            reason = "different readback"
        elseif nowMs > request.deadlineAtMs then
            reason = "no confirmation"
        elseif areValuesEqual(key, value, request.target) then
            origin = getRequestOrigin(request)
            pendingWrites[key], retryAtMs[key], lastFailure[key] = nil, nil, nil
        end
        if reason then rejectWrite(key, request, reason) end
    end

    if origin or not areValuesEqual(key, value, Graphics.actual[key]) then changedFrameAtMs[key] = frameAtMs end
    Graphics.actual[key] = value
    if value ~= nil then
        if key == "view" and not origin and not areValuesEqual(key, value, lastValidValues[key]) then
            Graphics.viewRevision = Graphics.viewRevision + 1
        end
        lastValidValues[key] = value
    end
    return origin, reason
end

local function publishSettings(values)
    -- Charge the preceding interval to the preceding setting. No callback
    -- may see the new FSR code alongside old effects or a stale view revision.
    if values.fsr ~= Graphics.actual.fsr then Rapo.statistics.flush() end
    local previous = lastValidValues.fsr
    local nowMs, frameAtMs = GetGameTimeMilliseconds(), Sampling.getFrameAtMs()
    if expiredFsrWrite and nowMs >= retryAtMs.fsr then expiredFsrWrite = nil end
    local fsrRequest, outcomes
    for _, key in ipairs(settingKeys) do
        local request = pendingWrites[key]
        local origin, reason = observeSetting(key, values[key], nowMs, frameAtMs)
        if origin or reason then
            outcomes = outcomes or {}
            outcomes[key] = { request = request, reason = reason }
            if key == "fsr" and origin then fsrRequest = request end
        end
    end
    -- Commands and setting events can also invalidate the observed floor.
    -- Publish even an unavailable group before dispatching any notices.
    Rapo.onSettingsPublished()
    if values.fsr and (fsrRequest or (previous and values.fsr ~= previous)) then
        observeFsrChange(previous, values.fsr, fsrRequest, nowMs)
    end
    if outcomes then
        for _, key in ipairs(settingKeys) do
            local outcome = outcomes[key]
            if outcome and outcome.reason then
                reportRejection(key, outcome.request, outcome.reason)
            elseif outcome then
                Output.settingConfirmed(key, values[key], getRequestOrigin(outcome.request))
            end
        end
    end
end

local function readAllSettings()
    local values = {}
    for _ = 1, MAX_POLL_PASSES do
        isRefreshPending = false
        for _, key in ipairs(settingKeys) do values[key] = readSetting(key) end
        if not isRefreshPending then publishSettings(values) end
        if not isRefreshPending then return end
    end
    -- A getter or listener keeps mutating the group. Retire stale facts and
    -- keep deadlines moving. A later ordinary poll can restore a stable group.
    publishSettings({})
end

function Graphics.isSynchronizing()
    return isWriting or isPolling
end

function Graphics.poll(changedSettingId)
    if not Rapo.enabled then return end
    -- A setter (or the pre-submit observer) is always followed by a poll.
    -- Events inside a poll instead require a fresh pass before it returns.
    if isWriting or isPolling then
        isRefreshPending = true
        return
    end
    -- A first valid reading alone establishes a baseline. An explicit FSR
    -- change without a previous reading can also identify a player override,
    -- provided no outstanding or late request can account for the event.
    local firstChangeRevision = changedSettingId ~= nil and changedSettingId == settingIds.fsr
        and not lastValidValues.fsr and not pendingWrites.fsr and not expiredFsrWrite
        and Rapo.getFsrEnvironmentRevision()
    isPolling = true
    local success, failure = pcall(readAllSettings)
    isPolling = false
    if not success then error(failure) end
    -- A getter can switch visits. Do not transfer the hint to another visit
    -- or retain it for an unrelated later reading.
    if firstChangeRevision and Graphics.actual.fsr and firstChangeRevision == Rapo.getFsrEnvironmentRevision() then
        Rapo.onFsrOverride()
    end
end

local function submitSetting(key, value)
    if settingIds[key] and SETTING_TYPE_GRAPHICS then
        if key == "view" then value = string.format("%.2f", value) end
        if key == "fsr" then value = nativeFsrByCode[value] end
        return pcall(SetSetting, SETTING_TYPE_GRAPHICS, settingIds[key], value)
    end
    if key ~= "fsr" and key ~= "view" then return pcall(SetCVar, key, value) end
    return false
end

local function isValidTarget(key, target)
    if key == "fsr" then return nativeFsrByCode[target] ~= nil end
    if key == "view" then
        return type(target) == "number" and target >= viewRange.minValue and target <= viewRange.maxValue
            and areValuesEqual(key, target, tonumber(string.format("%.2f", target)))
    end
    if target ~= "0" and target ~= "1" then return false end
    for _, effect in ipairs(Rapo.effects) do
        if key == effect then return true end
    end
    return false
end

-- Return (accepted, submitted). A preflight failure never consumes a
-- one-shot Off recovery. A rejected engine call still counts as submitted.
function Graphics.request(key, target, origin, canCommit)
    if not Rapo.enabled or isWriting or isPolling or not isValidTarget(key, target) then return false end
    local snapshot, fsrSnapshot = Graphics.actual[key], Graphics.actual.fsr
    local contextRevision = Rapo.contextRevision
    local fsrEnvironmentRevision = key == "fsr" and Rapo.getFsrEnvironmentRevision() or nil
    local viewRevision = Graphics.viewRevision
    local function isSnapshotCurrent()
        if not Rapo.enabled then return false end
        if fsrEnvironmentRevision and fsrEnvironmentRevision ~= Rapo.getFsrEnvironmentRevision() then return false end
        return origin == "startup" or (contextRevision == Rapo.contextRevision
            and (key ~= "view" or viewRevision == Graphics.viewRevision) and fsrSnapshot == Graphics.actual.fsr
            and snapshot ~= nil and areValuesEqual(key, snapshot, Graphics.actual[key]))
    end
    local function isCurrent()
        return Graphics.canSubmit(key) and (origin == "startup" or Rapo.canAdjust()) and isSnapshotCurrent()
    end
    Graphics.poll()
    if not isCurrent() then return false end
    local previous = Graphics.actual[key]
    if areValuesEqual(key, previous, target) then return true end

    -- Diagnostics can re-enter ESO and trigger a change. Its result never
    -- authorizes a write. Refresh even on a skipped or unavailable observer.
    local diagnosticToken
    if key == "fsr" and isDowngrade(origin) then
        isWriting = true
        diagnosticToken = Rapo.diagnostics.call("beginDowngrade", previous, target, GetGameTimeMilliseconds())
        isWriting = false
        Graphics.poll()
    end
    -- Policy owners check the published group. Even a final engine query
    -- (e.g. combat state) may trigger events. Never commit across that edge.
    local checked, eligible = true, isCurrent()
    if eligible and canCommit then
        isWriting = true
        checked, eligible = pcall(canCommit, origin, target)
        -- Video changes need not dispatch an event. A guard that queries
        -- combat can itself straddle one. Verify the group it approved.
        if checked and eligible and not isRefreshPending then
            for _, setting in ipairs(settingKeys) do
                if not areValuesEqual(setting, readSetting(setting), Graphics.actual[setting]) then
                    isRefreshPending = true
                    break
                end
            end
        end
        isWriting = false
        if isRefreshPending then
            Graphics.poll()
            eligible = false
        end
    end
    -- Keep the final retry, load guard and deadline reads in a single
    -- reservation. Even the last clock read can synchronously dispatch a
    -- settings event. No engine calls between validation and taking the slot.
    local function getDeadline()
        if isRetryDue(key) and (origin == "startup" or Rapo.canAdjust()) and isSnapshotCurrent() then
            local deadline = GetGameTimeMilliseconds() + READBACK_TIMEOUT_MS
            if key == "fsr" and not Rapo.canCommitFsrEnvironment(origin) then return end
            -- A player may choose a different mode while the region query
            -- runs, even on clients that send no settings notification.
            if key == "fsr" and readSetting(key) ~= previous then
                isRefreshPending = true
                return
            end
            return deadline
        end
    end
    local deadlineAtMs
    if checked and eligible and isSlotOpen(key) then
        isWriting = true
        checked, deadlineAtMs = pcall(getDeadline)
        isWriting = false
        if not checked then eligible = deadlineAtMs end
        if isRefreshPending then
            Graphics.poll()
            deadlineAtMs = nil
        end
    end
    if not checked or not deadlineAtMs or not isSnapshotCurrent() then
        if diagnosticToken then Rapo.diagnostics.call("reset", Graphics.actual.fsr, "write-withdrawn") end
        if not checked then error(eligible) end
        return false
    end
    local request = {
        from = previous, target = target, origin = origin,
        fsrEnvironmentRevision = fsrEnvironmentRevision,
        deadlineAtMs = deadlineAtMs,
    }
    pendingWrites[key] = request
    isWriting = true
    local success, result = submitSetting(key, target)
    isWriting = false
    success = success and result ~= false
    if not success then rejectWrite(key, request, "API error") end
    Graphics.poll()
    if not success then
        reportRejection(key, request, "API error")
        return false, true
    end
    if diagnosticToken then Rapo.diagnostics.call("armDeadline", diagnosticToken) end
    if pendingWrites[key] == request then
        -- The endpoint is inclusive. An early poll in the same frame may see
        -- the old value. Check again after the setter's queued work, even on
        -- clients that do not dispatch a change event. Never backdate a read.
        zo_callLater(function()
            if pendingWrites[key] == request then Graphics.poll() end
        end, math.max(0, request.deadlineAtMs - GetGameTimeMilliseconds()))
        -- Either clock or scheduler can synchronously deliver the readback.
        if pendingWrites[key] == request then
            local submittedAtMs = request.deadlineAtMs - READBACK_TIMEOUT_MS
            Output.settingPending(key, request.from, target, origin, submittedAtMs)
        end
        return true, true
    end
    return Graphics.isConfirmed(key, target), true
end

function Graphics.getNextView(isIncreasing)
    local distance = Graphics.actual.view
    if not distance then return nil end
    distance = getViewIdentity(distance)
    local levels = Rapo.viewLevels
    for index = 1, #levels do
        local level = levels[isIncreasing and index or #levels - index + 1]
        if (isIncreasing and level > distance)
            or (not isIncreasing and level < distance) then return level end
    end
end

local function readStartupSetting(key)
    local ok, value = pcall(GetCVar, key)
    if ok then return value end
end

local function areSettingsEqual(actual, target)
    local actualNumber, targetNumber = tonumber(actual), tonumber(target)
    return actual == target or (actualNumber and targetNumber and math.abs(actualNumber - targetNumber) < 0.0000001)
end

local function setStartupResolution(settings)
    local width = tonumber(readStartupSetting("FullscreenWidth"))
    local height = tonumber(readStartupSetting("FullscreenHeight"))
    if not width or not height or width <= 0 or height <= 0 then
        width, height = 1920, 1080
    elseif math.max(width, height) > 1920 then
        local ratio = math.max(width, height) / math.min(width, height)
        local shortEdge = math.abs(ratio - 1.6) < 0.05 and 1200 or 1080
        if width > height then width, height = 1920, shortEdge else width, height = shortEdge, 1920 end
    end
    settings.FullscreenWidth, settings.FullscreenHeight = tostring(width), tostring(height)
end

-- Resolve the zone first, even if the static profile fired on a loading
-- screen. A character arriving in Cyrodiil never owes a Quality write.
function Graphics.initializeFsr()
    if not startupFsrPending or not Rapo.canInitializeFsr() then return end
    startupFsrPending = false
    if Rapo.getFsrEnvironmentRevision() ~= 0 then return end
    if Graphics.isConfirmed("fsr", "3") then
        Output.initialFsrUnchanged("3")
    else
        Graphics.request("fsr", "3", "startup")
    end
end

-- The startup profile is a one-shot policy. Later changes are visible in
-- /rapo sync, without repeatedly overriding the player.
function Graphics.initialize(profile)
    if not Rapo.enabled or next(startupTargets) then return end
    local settings = {
        ["MinFrameTime.2"] = profile.minFrameTime2,
        ["PFX_GLOBAL_MAXIMUM"] = "768",
        ["PFX_SUPPRESS_DISTANCE"] = "35",
        ["CHARACTER_RESOLUTION"] = profile.characterResolution,
        ["ANTIALIASING_TYPE"] = "2",
        ["AntiAliasingSettingUpgraded"] = "1",
        ["OCCLUSION_CULLING_ENABLED"] = "1",
        ["BACKGROUND_FPS_LIMIT"] = profile.backgroundFpsLimit,
        ["USE_BACKGROUND_FPS_LIMIT"] = "1",
        ["DistantFoliageEnabled"] = "1",
        ["CachedRLREnabled"] = "1",
        ["SUB_SAMPLING"] = "2",
        ["WaterReflectionSettingUpgraded"] = "1",
        ["PLANAR_WATER_REFLECTION_QUALITY"] = profile.planarWaterReflectionQuality,
        ["SCREENSPACE_WATER_REFLECTION_QUALITY"] = profile.screenSpaceWaterReflectionQuality,
        ["REFLECTION_QUALITY"] = "0",
        ["PARTICLE_DENSITY"] = "1",
        ["HIGH_RESOLUTION_SHADOWS"] = "0",
        ["SHADOWS"] = profile.shadowQuality,
        ["CHARACTER_LIGHTING"] = "0",
        ["TerrainShadowsEnabled"] = "0",
        ["GPUSmoothingFrames"] = "10",
        ["MIP_LOAD_SKIP_LEVELS"] = "0",
        ["RAIN_WETNESS"] = "1",
        ["LENS_FLARE"] = "1",
        ["ANTI_ALIASING"] = "1",
        ["AMBIENT_OCCLUSION_TYPE"] = "4",
        ["BLOOM"] = "0",
        ["DepthofFieldSettingUpgraded"] = "1",
        ["DEPTH_OF_FIELD_MODE"] = "3",
        ["DEPTH_OF_FIELD"] = "1",
        ["DIFFUSE_2_MAPS"] = "1",
        ["DETAIL_MAPS"] = "1",
        ["NORMAL_MAPS"] = "1",
        ["SPECULAR_MAPS"] = "1",
        ["CLUTTER_2D_QUALITY"] = profile.clutter2DQuality,
        ["CLUTTER_2D"] = "1",
        ["RENDERTHREAD"] = "1",
        ["VSYNC_INTERVAL"] = "1",
        ["VSYNC"] = "0",
        ["MAX_ANISOTROPY"] = "3",
    }
    setStartupResolution(settings)
    startupTargets = settings
    for key, target in pairs(settings) do
        local value = readStartupSetting(key)
        if not Rapo.enabled then return end
        if not areSettingsEqual(value, target) then
            local ok = pcall(SetCVar, key, target)
            if not ok then Output.startupWriteFailed(key) end
        end
    end
    Graphics.poll()
    startupFsrPending = true
    Graphics.initializeFsr()
    for _, key in ipairs(Rapo.effects) do Graphics.request(key, "0", "startup") end
    Graphics.request("view", Rapo.normalView, "startup")
    -- Some CVars are applied after the frame. Audit without writing again.
    zo_callLater(function() Graphics.audit(false) end, STARTUP_AUDIT_DELAY_MS)
end

-- Some startup settings also appear in the Video panel. Compare both
-- surfaces, including options that ESO applies only on Apply or restart.
-- Never call ApplySettings globally: it may commit unrelated player edits.
local panelIds = {
    VSYNC = GRAPHICS_SETTING_VSYNC,
    RENDERTHREAD = GRAPHICS_SETTING_RENDERTHREAD,
    ANTIALIASING_TYPE = GRAPHICS_SETTING_ANTIALIASING_TYPE,
    USE_BACKGROUND_FPS_LIMIT = GRAPHICS_SETTING_USE_BACKGROUND_FPS_LIMIT,
    BACKGROUND_FPS_LIMIT = GRAPHICS_SETTING_BACKGROUND_FPS_LIMIT,
    MIP_LOAD_SKIP_LEVELS = GRAPHICS_SETTING_MIP_LOAD_SKIP_LEVELS,
    SUB_SAMPLING = GRAPHICS_SETTING_SUB_SAMPLING,
    SHADOWS = GRAPHICS_SETTING_SHADOWS,
    SCREENSPACE_WATER_REFLECTION_QUALITY = GRAPHICS_SETTING_SCREENSPACE_WATER_REFLECTION_QUALITY,
    PLANAR_WATER_REFLECTION_QUALITY = GRAPHICS_SETTING_PLANAR_WATER_REFLECTION_QUALITY,
    PFX_GLOBAL_MAXIMUM = GRAPHICS_SETTING_PFX_GLOBAL_MAXIMUM,
    PFX_SUPPRESS_DISTANCE = GRAPHICS_SETTING_PFX_SUPPRESS_DISTANCE,
    AMBIENT_OCCLUSION_TYPE = GRAPHICS_SETTING_AMBIENT_OCCLUSION_TYPE,
    OCCLUSION_CULLING_ENABLED = GRAPHICS_SETTING_OCCLUSION_CULLING_ENABLED,
    CLUTTER_2D_QUALITY = GRAPHICS_SETTING_CLUTTER_2D_QUALITY,
    DEPTH_OF_FIELD_MODE = GRAPHICS_SETTING_DEPTH_OF_FIELD_MODE,
    CHARACTER_RESOLUTION = GRAPHICS_SETTING_CHARACTER_RESOLUTION,
    BLOOM = GRAPHICS_SETTING_BLOOM,
}

-- Display-only snapshots from optional UI hooks and client getters must
-- never hand a settings table (in particular viewRange) to an output sink.
local function auditValue(value)
    local kind = type(value)
    if kind == "number" or kind == "string" or kind == "boolean" then return value end
    return nil
end

local function getAuditState(key)
    return pendingWrites[key] and "pending" or (lastFailure[key] and "failed" or nil)
end

local function compareStartup()
    local count, differences, readings = 0, {}, {}
    for key, target in pairs(startupTargets) do
        local value = readStartupSetting(key)
        count = count + 1
        local video = value
        if panelIds[key] then
            local ok, observed = pcall(GetSetting, SETTING_TYPE_GRAPHICS, panelIds[key])
            video = ok and observed or nil
        end
        if not areSettingsEqual(value, target) or not areSettingsEqual(video, target) then
            differences[#differences + 1] = key
            readings[key] = { value = auditValue(value), video = auditValue(video) }
        end
    end
    return count, differences, readings
end

-- An on-demand tooltip is a read-only view. Polling the controller here
-- would publish setting changes and could produce automatic chat output.
function Graphics.snapshot()
    if not Rapo.enabled then return end
    local count, differences = compareStartup()
    local view = readSetting("view")
    return {
        fsr = readSetting("fsr"), view = view and Rapo.toViewSlider(view),
        ally = readSetting("SHOW_ADDITIONAL_ALLY_EFFECTS"), distortion = readSetting("DISTORTION"),
        rays = readSetting("GOD_RAYS"), count = count, differences = #differences,
        states = { fsr = getAuditState("fsr"), view = getAuditState("view"),
            ally = getAuditState("SHOW_ADDITIONAL_ALLY_EFFECTS"), distortion = getAuditState("DISTORTION"),
            rays = getAuditState("GOD_RAYS") },
    }
end

-- A summary needs no detailed rows, client formatter or diagnostic log.
function Graphics.audit(display)
    if not Rapo.enabled then return end
    local isVerbose = display == true
    Graphics.poll()
    local count, differences, readings = compareStartup()
    if display == "summary" then
        local actual = Graphics.actual
        Output.settingsSummary(actual.fsr, actual.view and Rapo.toViewSlider(actual.view),
            actual.SHOW_ADDITIONAL_ALLY_EFFECTS, actual.DISTORTION, actual.GOD_RAYS,
            getAuditState("fsr"), getAuditState("view"), getAuditState("SHOW_ADDITIONAL_ALLY_EFFECTS"),
            getAuditState("DISTORTION"), getAuditState("GOD_RAYS"), count, #differences, Rapo.usedLayoutFallback)
        return #differences
    end
    table.sort(differences)
    if isVerbose then
        if Rapo.usedLayoutFallback then Output.layoutFallback() end
        for _, key in ipairs(settingKeys) do
            local item, value = pendingWrites[key], Graphics.actual[key]
            local slider, label, native
            if key == "view" and value then
                slider = Rapo.toViewSlider(value)
                if ZO_Options_GetFormattedSliderValues then
                    local ok, shown = pcall(ZO_Options_GetFormattedSliderValues, viewRange, value)
                    if ok and shown then label = auditValue(shown) end
                end
            end
            if key == "fsr" and value then native = nativeFsrByCode[value] end
            local failure = lastFailure[key]
            Output.currentSetting(key, value, item and item.target, failure and failure.reason,
                failure and failure.target, slider, #Rapo.viewLevels + 1, label, native)
        end
        Output.startupAudit(count, #differences)
    end
    for _, key in ipairs(differences) do
        local reading = readings[key]
        Output.startupDifference(isVerbose, key, reading.value, startupTargets[key], panelIds[key] ~= nil, reading.video)
    end
    return #differences
end
