TacticalDisplay = TacticalDisplay or {}
TacticalDisplay.Data = TacticalDisplay.Data or {}
TacticalDisplay.Data.Damages = TacticalDisplay.Data.Damages or {}
local _Damages = TacticalDisplay.Data.Damages
-------------------------------------------------------------------------------
-- Track opponent damages
--
-- opponent = {
--     damages = {
--         lastBucketPos = 210,
--         damageRing = {},     -- damage in the current one-second window
--         directHitRing = {},  -- direct-hit count in the current window
--     },
--     peakDps = 3500,          -- weighted DPS estimate; displayed by the panel
--     peakDpsWeight = 15,      -- decaying confidence weight for peakDps
-- }
-------------------------------------------------------------------------------

local _LogDebug = TacticalDisplay.Utilities.LogDebug

local _debugLog -- boolean

local BUCKET_MS = 1000
local BUCKETS_PER_SEC = 1000 / BUCKET_MS
local WINDOW_SECONDS = 1
local WINDOW_BUCKETS = WINDOW_SECONDS * BUCKETS_PER_SEC

local OLD_WEIGHT_FACTOR = 0.7
local NEW_WEIGHT_FACTOR = 0.3

local function GetRingSlot(bucketPos)
    return (bucketPos % WINDOW_BUCKETS) + 1
end

-- Evaluates the single one-second window currently sitting in the ring,
-- ending at `damages.lastBucketPos`, and updates `opponent.peakDps`.
local function EvaluateCurrentWindow(opponent)
    local damages = opponent.damages
    local endBucket = damages.lastBucketPos
    local startBucket = endBucket - WINDOW_BUCKETS + 1
    local windowSum = 0
    local directHitCount = 0

    for bucket = startBucket, endBucket do
        local slot = GetRingSlot(bucket)
        windowSum = windowSum + damages.damageRing[slot]
        directHitCount = directHitCount + damages.directHitRing[slot]
    end

    local windowDps = windowSum / WINDOW_SECONDS
    local oldWeight = (opponent.peakDpsWeight or 0) * OLD_WEIGHT_FACTOR
    local newWeight = directHitCount * NEW_WEIGHT_FACTOR

    if newWeight > 0 then
        local totalWeight = oldWeight + newWeight
        local oldDps = opponent.peakDps or 0
        opponent.peakDps = (oldDps * oldWeight + windowDps * newWeight) / totalWeight
        opponent.peakDpsWeight = totalWeight
        if _debugLog then
            _LogDebug(string.format("update DPS for %s: %.1f => %.1f (hits %d)",
                opponent.name, oldDps, opponent.peakDps, directHitCount))
        end
    end
end

local function AdvanceBuckets(damages, targetBucketPos)
    local lastPos = damages.lastBucketPos
    local diff = targetBucketPos - lastPos

    if diff >= WINDOW_BUCKETS then
        for i = 1, WINDOW_BUCKETS do
            damages.damageRing[i] = 0
            damages.directHitRing[i] = 0
        end
    else
        for bucket = lastPos + 1, targetBucketPos do
            local slot = GetRingSlot(bucket)
            damages.damageRing[slot] = 0
            damages.directHitRing[slot] = 0
        end
    end

    damages.lastBucketPos = targetBucketPos
end

function _Damages.EnsureOpponentDamages(opponent)
    opponent.damages = {
        damageRing = {},
        directHitRing = {},
    }
    for i = 1, WINDOW_BUCKETS do
        opponent.damages.damageRing[i] = 0
        opponent.damages.directHitRing[i] = 0
    end
end

-- Push new damage at `nowMs`. Snapshot the completed one-second window before
-- advancing the ring and overwriting expired buckets.
function _Damages.UpdateOpponentDamages(opponent, totalDamage, nowMs, isDirect)
    local damages = opponent.damages
    local nextPos = math.floor(nowMs / BUCKET_MS)

    local lastPos = damages.lastBucketPos
    if not lastPos then
        damages.lastBucketPos = nextPos
    elseif nextPos > lastPos then
        EvaluateCurrentWindow(opponent)
        AdvanceBuckets(damages, nextPos)
    elseif nextPos < lastPos then
        return
    end

    local slot = GetRingSlot(nextPos)
    damages.damageRing[slot] = damages.damageRing[slot] + (totalDamage or 0)
    if isDirect then
        damages.directHitRing[slot] = damages.directHitRing[slot] + 1
    end
end

-------------------------------------------------------------------------------

function _Damages.Initialize(savedVars, debug)
    _debugLog = debug
end

function _Damages.Enable()
end

function _Damages.Disable()
end

function _Damages.UpdateParameters(debug)
    _debugLog = debug
end
