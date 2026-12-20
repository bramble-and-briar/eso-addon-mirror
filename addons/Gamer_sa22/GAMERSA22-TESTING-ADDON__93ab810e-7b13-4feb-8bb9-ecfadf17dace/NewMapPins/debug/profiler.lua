local DEFAULT_BUFFER_LIMIT = 100
local AVERAGE_SAMPLE_COUNT = 5

local perf = {}
GLOBAL_MP_Perf = perf

local defaultBufferLimit = DEFAULT_BUFFER_LIMIT
local tagOrder = {}
local entries = {}
local activeStarts = {}

local function normalizeLimit(limit)
    limit = tonumber(limit)
    if not limit then return nil end

    limit = math.floor(limit)
    if limit < 1 then limit = 1 end
    return limit
end

local function trimSamples(samples, limit)
    while #samples > limit do
        table.remove(samples, 1)
    end
end

local function getEntry(tag, create)
    local entry = entries[tag]
    if not entry and create then
        entry = {
            tag = tostring(tag),
            samples = {},
        }
        entries[tag] = entry
        tagOrder[#tagOrder + 1] = tag
    end
    return entry
end

local function calculateAverageMs(samples)
    local count = #samples
    if count == 0 then return 0, 0 end

    local first = count - AVERAGE_SAMPLE_COUNT + 1
    if first < 1 then first = 1 end

    local total = 0
    for i = first, count do
        total = total + samples[i]
    end

    local sampleCount = count - first + 1
    return total / sampleCount * 1000, sampleCount
end

function perf.Start(tag)
    if tag == nil then return end
    activeStarts[tag] = GetGameTimeSeconds()
end

function perf.Finish(tag)
    if tag == nil then return end

    local startTime = activeStarts[tag]
    if not startTime then return end
    activeStarts[tag] = nil

    local elapsed = GetGameTimeSeconds() - startTime
    if elapsed < 0 then elapsed = 0 end

    local entry = getEntry(tag, true)
    entry.samples[#entry.samples + 1] = elapsed
    trimSamples(entry.samples, entry.limit or defaultBufferLimit)
end

-- With tag: override the buffer limit for that tag only.
-- Without tag: set the default limit for all tags without an override.
function perf.SetBufferLimit(limit, tag)
    limit = normalizeLimit(limit)
    if not limit then return end

    if tag ~= nil then
        local entry = getEntry(tag, true)
        entry.limit = limit
        trimSamples(entry.samples, limit)
        return
    end

    defaultBufferLimit = limit
    for _, entry in pairs(entries) do
        if not entry.limit then
            trimSamples(entry.samples, defaultBufferLimit)
        end
    end
end

function perf.Reset()
    tagOrder = {}
    entries = {}
    activeStarts = {}
end

function perf.GetStats()
    local stats = {}
    for i = 1, #tagOrder do
        local entry = entries[tagOrder[i]]
        if entry and #entry.samples > 0 then
            local averageMs, averageSampleCount = calculateAverageMs(entry.samples)
            stats[#stats + 1] = {
                tag = entry.tag,
                avgMs = averageMs,
                lastMs = entry.samples[#entry.samples] * 1000,
                averageSampleCount = averageSampleCount,
                storedSampleCount = #entry.samples,
                bufferLimit = entry.limit or defaultBufferLimit,
            }
        end
    end
    return stats
end
