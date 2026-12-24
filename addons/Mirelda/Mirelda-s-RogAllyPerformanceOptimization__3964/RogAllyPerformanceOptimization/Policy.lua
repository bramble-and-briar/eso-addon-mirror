-- Mirelda's RogAllyPerformanceOptimization
-- Version: 2.0.2
-- Note: Gamepad settings and notices are optional. Switching off control
-- leaves the player's graphics alone and preserves the playtime clock.
-- The account-wide SavedVariables global must remain separate from this namespace.
-- Edit this layout in nominal ESO slider units (0..100). Length determines
-- the number of normal levels. The first and last define the floor and top.
local viewLayout = {
    combat = 10,
    normal = { 15, 20, 25, 30, 35, 40, 45, 50, 55 },
}

-- Per-mode edits override shared edits. These author settings are resolved
-- once, before any observation. Missing overrides follow their parent line.
local sharedOverrides = {}
local modeOverrides = { ["45fps"] = {}, ["60fps"] = {} }

-- Control durations use active milliseconds. Idle age uses game time.
-- Each real check contributes at most one vote, even after missed deadlines.
local ruleDefaults = {
    lockAfterMs = 5700, lockRecoveryDurationMs = 1200, unlockStableMs = 12000,
    recoveryHoldMs = 1200, recoveryLowCount = 3,
    idleAgeMs = 270000, capMinFps = 27, capMaxFps = 33,
    probeSampleCount = 5, probeRequiredHits = 3, exitAboveFps = 35, exitSampleCount = 3,

    -- Two independent rolling totals. A spent duration cannot score again
    -- on the same track. Already awarded points do not age out.
    downWindowMs = 5700, downLowMs = 3306, downSevereMs = 1710,
    downLowPoints = 2, downSeverePoints = 3, downScoreTarget = 5,
    downCheckMs = 1500, downMinSupportMs = 100,
    -- After a normal downgrade, require both reliable coverage and a
    -- high severe share of that coverage. Bound each individual gap.
    emergencyWindowMs = 20000, emergencyGapMs = 1000,
    emergencySeverePercent = 80, emergencyCoveragePercent = 50,
    normalChecks = 12, normalLowHits = 7, normalSevereHits = 4,
    combatChecks = 17, combatLowHits = 10, combatSevereHits = 6,

    upWindowMs = 60000, upHighMs = 45000, upGraceMs = 3000,
    upChecks = 24, upCheckMs = 1500, upRetryMs = 300,
    recoveryMinMs = 800, recoveryMaxMs = 4000, recoveryLowPercent = 80,
    shortFailurePoints = 2, mostlyLowPoints = 1, relapseLowCount = 2, relapsePoints = 3,
}

local inheritedFps = {
    reboundFps = "highFps", ordinaryRaiseFloorFps = "lowFps",
    unlockFps = "lowFps", recoveryFps = "lowFps", relapseFps = "lowFps",
    warningFps = "severeFps", restoreEffectFps = "highFps",
    reviewDropFps = "dropFps", reviewSevereFps = "severeFps", emergencyFps = "severeFps",
    upFps = "highFps", upReviewFps = "highFps", upReviewFloorFps = "lowFps",
}

local timingDefaults = {
    normalWindowMs = 3000, lockWindowMs = 1000, unlockWindowMs = 1200, upRecentMs = 1500,
    downRecentMs = 300,
    viewCooldownMs = 900, effectCooldownMs = 600, unlockLimitMs = 100000, relapseWindowMs = 7000,
    switchCooldownMs = 45000, downCooldownMs = 1000, upCooldownMs = 15000, upExternalMs = 60000,
}

-- Optional modules publish their own interfaces when ready. A silent
-- receiver uses the same function for every event and allocates no queues.
local function noop() end
local emptyOutput = setmetatable({}, { __index = function() return noop end })
RAPO_Handheld = {
    name = "RogAllyPerformanceOptimization",
    version = "2.0.2",
    output = emptyOutput, emptyOutput = emptyOutput,
    statistics = { initialize = noop, start = noop, flush = noop, reportIfDue = noop, report = noop, snapshot = noop },
    diagnostics = { call = function() end },
    viewRange = { minValue = 0.4, maxValue = 2, showValueMin = 0, showValueMax = 100 },
    thresholds = {
        ["45fps"] = { lowFps = 42.6, highFps = 44, dropFps = 41, severeFps = 36 },
        ["60fps"] = { lowFps = 53, highFps = 58.5, dropFps = 53, severeFps = 43 },
    },
    profiles = {
        ["45fps"] = {
            minFrameTime2 = "0.02222222", backgroundFpsLimit = "45",
            screenSpaceWaterReflectionQuality = "2", planarWaterReflectionQuality = "2",
            clutter2DQuality = "3", characterResolution = "0", shadowQuality = "3",
        },
        ["60fps"] = {
            minFrameTime2 = "0.01666667", backgroundFpsLimit = "60",
            screenSpaceWaterReflectionQuality = "4", planarWaterReflectionQuality = "3",
            clutter2DQuality = "4", characterResolution = "3", shadowQuality = "4",
        },
    },
    -- Observation windows use active time. The margin only affects storage.
    mainIntervalMs = 300, lockIntervalMs = 100,
    cyrodiilDelayMs = 60000, cyrodiilFsr = "2",
    historyMarginMs = 100, rules = {},
    effects = { "SHOW_ADDITIONAL_ALLY_EFFECTS", "DISTORTION", "GOD_RAYS" },
}

local Rapo = RAPO_Handheld
-- Keep technical intervals fixed. Evidence length, scheduling and eligibility
-- answer different questions, even where two defaults happen to coincide.
local function isValidLayer(layer, lines)
    if type(layer) ~= "table" then return false end
    for key, value in pairs(layer) do
        if type(value) ~= "number" or not (value > 0 and value <= 86400000) then return false end
        if lines[key] or inheritedFps[key] or key == "capMinFps" or key == "capMaxFps" or key == "exitAboveFps" then
            if value <= 5 or value > 200 then return false end
        elseif not (ruleDefaults[key] or timingDefaults[key]) or value % 1 ~= 0 then
            return false
        end
    end
    return true
end

local function resolveProfile(lines, shared, edits)
    local function resolve(values)
        local result = {}
        for key, value in pairs(values) do result[key] = edits[key] or shared[key] or value end
        return result
    end
    local thresholds, rules = resolve(lines), resolve(ruleDefaults)
    for key, source in pairs(inheritedFps) do
        thresholds[key] = edits[key] or shared[key] or thresholds[source]
    end
    local timing = resolve(timingDefaults)
    -- A short vote can use its entire block as the default tail. A stated
    -- override must fit that block and is validated without truncation.
    if not edits.downRecentMs and not shared.downRecentMs then
        timing.downRecentMs = math.min(timing.downRecentMs, rules.downCheckMs)
    end
    return thresholds, rules, timing
end

local function isValidProfile(lines, rules, timing, cap)
    for key in pairs(inheritedFps) do
        if lines[key] > cap then return false end
    end
    -- Severe observations also count as low. A higher severe target would
    -- be permanently hidden by the low path during the same review.
    return lines.lowFps > 20 and lines.lowFps < lines.highFps and lines.highFps <= cap
        and lines.severeFps > 20 and lines.severeFps < lines.dropFps and lines.dropFps < lines.highFps
        and lines.reboundFps >= lines.lowFps and lines.upFps >= 20
        and lines.reviewSevereFps < lines.reviewDropFps
        and lines.emergencyFps > 20 and lines.emergencyFps <= lines.severeFps
        and rules.emergencySeverePercent <= 100 and rules.emergencyCoveragePercent <= 100
        and rules.capMinFps <= rules.capMaxFps and rules.capMaxFps < rules.exitAboveFps
        and rules.exitAboveFps < cap and rules.probeRequiredHits <= rules.probeSampleCount
        and rules.recoveryMinMs <= rules.recoveryMaxMs and rules.recoveryLowPercent <= 100
        and rules.unlockStableMs < timing.unlockLimitMs
        and math.max(timing.normalWindowMs, timing.lockWindowMs, timing.unlockWindowMs,
            timing.upRecentMs, rules.downCheckMs, rules.downWindowMs) <= 60000
        and rules.downLowMs <= rules.downWindowMs and rules.downSevereMs <= rules.downWindowMs
        and rules.downCheckMs >= Rapo.lockIntervalMs and rules.downMinSupportMs <= rules.downCheckMs
        and timing.downRecentMs <= rules.downCheckMs
        and rules.normalSevereHits < rules.normalLowHits and rules.normalLowHits <= rules.normalChecks
        and rules.combatSevereHits < rules.combatLowHits and rules.combatLowHits <= rules.combatChecks
        and rules.upHighMs <= rules.upWindowMs and rules.upCheckMs >= Rapo.lockIntervalMs
        and math.max(Rapo.mainIntervalMs, rules.upCheckMs) < rules.upWindowMs
        and rules.upRetryMs <= rules.upCheckMs
end

-- Reject an inconsistent layer as a whole. An omitted mode inherits all
-- shared settings. Never publish a mixture after a failed validation.
local function prepareProfile(mode, lines)
    local edits
    if type(modeOverrides) == "table" and isValidLayer(sharedOverrides, lines) then
        edits = modeOverrides[mode]
        if edits == nil then edits = {} end
        for key in pairs(modeOverrides) do
            if not Rapo.thresholds[key] then edits = nil end
        end
    end
    if isValidLayer(edits, lines) then
        local tuned, rules, timing = resolveProfile(lines, sharedOverrides, edits)
        if isValidProfile(tuned, rules, timing, mode == "45fps" and 45 or 60) then
            return tuned, rules, timing, false
        end
    end
    local original, rules, timing = resolveProfile(lines, {}, {})
    return original, rules, timing, true
end

local rulesByMode, timingByMode, rejectedModes = {}, {}, {}
for mode, lines in pairs(Rapo.thresholds) do
    Rapo.thresholds[mode], rulesByMode[mode], timingByMode[mode], rejectedModes[mode] = prepareProfile(mode, lines)
end

-- Decisions bind the rules table by reference during module loading.
-- The scheduler and sampler receive only their own durations.
function Rapo.selectTuning(mode)
    if Rapo.usedTuningFallback ~= nil then return end
    local timing, rules = timingByMode[mode], rulesByMode[mode]
    for key, value in pairs(rules) do Rapo.rules[key] = value end
    Rapo.normalWindowMs, Rapo.lockWindowMs = timing.normalWindowMs, timing.lockWindowMs
    Rapo.unlockWindowMs, Rapo.upRecentMs = timing.unlockWindowMs, timing.upRecentMs
    Rapo.downBlockMs = rules.downCheckMs
    Rapo.downRecentMs = timing.downRecentMs
    Rapo.rules.downConfirmMs = math.max(timing.downRecentMs, rules.downMinSupportMs, Rapo.lockIntervalMs)
    Rapo.historyWindowMs = math.max(timing.normalWindowMs, timing.lockWindowMs,
        timing.unlockWindowMs, timing.upRecentMs, rules.downCheckMs)
    Rapo.unlockLimitMs, Rapo.relapseWindowMs = timing.unlockLimitMs, timing.relapseWindowMs
    Rapo.viewCooldownMs, Rapo.effectCooldownMs = timing.viewCooldownMs, timing.effectCooldownMs
    Rapo.switchCooldownMs = timing.switchCooldownMs
    Rapo.upExternalMs = timing.upExternalMs
    Rapo.downCooldownMs, Rapo.upCooldownMs = timing.downCooldownMs, timing.upCooldownMs
    Rapo.usedTuningFallback = rejectedModes[mode]
end

-- ESO optionspanel_video_shared.lua defines 0.4..2 and a 0..100 slider.
-- Round the write to the same two decimals as the game. Never round readback.
local range = Rapo.viewRange
local gameSpan = range.maxValue - range.minValue
local sliderSpan = range.showValueMax - range.showValueMin

function Rapo.toViewSlider(gameView)
    return range.showValueMin + (gameView - range.minValue) / gameSpan * sliderSpan
end

local function toGameView(point)
    if type(point) == "number" and point >= range.showValueMin and point <= range.showValueMax and point % 1 == 0 then
        local gameView = range.minValue + (point - range.showValueMin) * gameSpan / sliderSpan
        return tonumber(string.format("%.2f", gameView))
    end
end

local function configureViewLevels(layout)
    if type(layout) ~= "table" or type(layout.normal) ~= "table" then return false end
    local combat = toGameView(layout.combat)
    if not combat then return false end
    local levels, previous = {}, combat
    for i, point in ipairs(layout.normal) do
        local target = toGameView(point)
        if not target or target <= previous then return false end
        levels[i], previous = target, target
    end
    if #levels == 0 then return false end
    for k in pairs(layout.normal) do
        if type(k) ~= "number" or k < 1 or k > #levels or k % 1 ~= 0 then return false end
    end
    Rapo.viewLevels = levels
    Rapo.combatView, Rapo.normalView, Rapo.maxView = combat, levels[1], previous
    return true
end

if not configureViewLevels(viewLayout) then
    Rapo.usedLayoutFallback = true
    local normal = {}
    for point = 15, 55, 5 do normal[#normal + 1] = point end
    configureViewLevels({combat = 10, normal = normal})
end
