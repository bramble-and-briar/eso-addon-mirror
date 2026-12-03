-- ErrorCatcherFrameUtils.lua: the add-ons' time in a frame, counted and worded (pure)
--
-- A console allows every add-on together a number of milliseconds of each frame (1000 in 2026). When they
-- run out the game stops running add-on code until the next frame and says so: "CPU time budget of 1000 ms
-- for add-ons reached this frame, no further add-on scripts will be executed until next frame." (as add-on
-- authors quote it). The game gives the time used in the frame under way and in the frame before, for all
-- add-ons together and none per add-on.
local FrameUtils = {}

-- A frame in which the add-ons took this long is counted as a slow one: a hitch the player sees.
FrameUtils.SLOW_MS = 50
-- A new longest frame of this length or more goes into the record.
FrameUtils.NOTE_MS = 25
-- A frame is a line when the add-ons took this share of what the game allows, and more than the last line said.
FrameUtils.LINE_SHARE = 0.2
-- By how much a frame has to pass the last one written to be a line itself.
FrameUtils.LINE_STEP = 1.25
-- A frame that took this share of what the game allows is a line whatever came before, the longest or not.
FrameUtils.HALF_SHARE = 0.5
-- The budget assumed for the shares above when the game gives none.
FrameUtils.DEFAULT_BUDGET_MS = 1000

---@return ErrorCatcherFrameStats
function FrameUtils.NewStats()
    return { count = 0, sum = 0, high = 0, highAge = 0, slow = 0 }
end

---Count one frame.
---@param stats ErrorCatcherFrameStats
---@param used number Milliseconds the add-ons took of it
---@return boolean longest It is the longest so far
function FrameUtils.Step(stats, used)
    stats.count = stats.count + 1
    stats.sum = stats.sum + used
    if used >= FrameUtils.SLOW_MS then
        stats.slow = stats.slow + 1
    end
    if used > stats.high then
        stats.high = used
        return true
    end
    return false
end

---Whether a frame is worth a line of its own.
---@param used number
---@param budget number|nil
---@param lastWritten number The longest frame a line was written for
---@return boolean
function FrameUtils.IsLine(used, budget, lastWritten)
    budget = type(budget) == "number" and budget > 0 and budget or FrameUtils.DEFAULT_BUDGET_MS
    if used >= budget * FrameUtils.HALF_SHARE then
        return true
    end
    return used >= budget * FrameUtils.LINE_SHARE and used >= lastWritten * FrameUtils.LINE_STEP
end

---The budget the game says ran out, read off its notice; nil for any other text.
---@param text any
---@return number|nil budget Milliseconds
function FrameUtils.ParseNotice(text)
    if type(text) ~= "string" then
        return nil
    end
    local budget = string.match(text, "CPU time budget of (%d+) ms")
    return budget and tonumber(budget) or nil
end

---The time from one reading of the frame under way to the next. The figure starts again with each frame, so
---a reading below the last is a new frame, and what it holds is all that is known of the stretch.
---@param last number|nil
---@param now number
---@return number
function FrameUtils.Between(last, now)
    if type(last) ~= "number" or now < last then
        return now
    end
    return now - last
end

---@param budget number|nil
---@return string
local function Of(budget)
    return type(budget) == "number" and string.format(" of %d", math.floor(budget + 0.5)) or ""
end

---A figure in whole milliseconds.
---@param milliseconds number
---@return string
local function Ms(milliseconds)
    return string.format("%d", math.floor(milliseconds + 0.5))
end
FrameUtils.Ms = Ms

---The frames so far, in words.
---@param stats ErrorCatcherFrameStats
---@param budget number|nil
---@return string
function FrameUtils.Words(stats, budget)
    return string.format("%s ms of add-on time over %d frames, the longest frame %s%s ms (%d s after UI load), %d frames of %d ms or more",
        Ms(stats.sum), stats.count, Ms(stats.high), Of(budget), stats.highAge, stats.slow, FrameUtils.SLOW_MS)
end

---What a record kept of its frames, as a line; nil when it kept none.
---@param record ErrorCatcherSessionRecord
---@return string|nil
function FrameUtils.RecordLine(record)
    if type(record.frameHigh) ~= "number" and type(record.frameLimit) ~= "number" and type(record.frameLoad) ~= "number" then
        return nil
    end
    local parts = {}
    if type(record.frameLoad) == "number" then
        parts[#parts + 1] = string.format("the frame the add-ons loaded in %s%s ms", Ms(record.frameLoad), Of(record.frameBudget))
    end
    if type(record.frameHigh) == "number" then
        parts[#parts + 1] = string.format("the add-ons' longest frame %s%s ms (%d s in)", Ms(record.frameHigh), Of(record.frameBudget),
            type(record.frameHighAge) == "number" and record.frameHighAge or 0)
    end
    if type(record.frameCount) == "number" and type(record.frameSum) == "number" then
        parts[#parts + 1] = string.format("%s ms of add-on time over %d frames, %d of them %d ms or more%s", Ms(record.frameSum),
            record.frameCount, type(record.frameSlow) == "number" and record.frameSlow or 0, FrameUtils.SLOW_MS,
            type(record.frameKeptAge) == "number" and string.format(" (as of %d s in)", record.frameKeptAge) or "")
    end
    if type(record.frameLimit) == "number" and record.frameLimit > 0 then
        parts[#parts + 1] = string.format("THE ADD-ON TIME LIMIT WAS REACHED %d time%s", record.frameLimit, record.frameLimit == 1 and "" or "s")
    end
    return "its frames: " .. table.concat(parts, "; ")
end

---The time the add-ons took while they loaded, by the add-on at whose load event it was read, as lines.
---@param entries ErrorCatcherLoadTime[] In load order
---@param minMs number A smaller figure is counted, not named
---@param maxChars number
---@return string[] lines
function FrameUtils.ByAddonLines(entries, minMs, maxChars)
    local sorted, restCount, restMs = {}, 0, 0
    for _, entry in ipairs(entries) do
        if entry.ms >= minMs then
            sorted[#sorted + 1] = entry
        else
            restCount, restMs = restCount + 1, restMs + entry.ms
        end
    end
    table.sort(sorted, function(left, right)
        if left.ms ~= right.ms then
            return left.ms > right.ms
        end
        return left.name < right.name
    end)
    local names = {}
    for index, entry in ipairs(sorted) do
        names[index] = string.format("%s %s", entry.name, Ms(entry.ms))
    end
    local lines = ErrorCatcher.ScanUtils.Pack("add-on time by add-on loaded after this one, ms (between the load event before and its own)", names, maxChars)
    if #names > 0 and restCount > 0 then
        lines[#lines + 1] = string.format("add-on time by add-on loaded after this one: %d more under %d ms each, %s ms together", restCount, minMs, Ms(restMs))
    end
    return lines
end

ErrorCatcher.FrameUtils = FrameUtils
