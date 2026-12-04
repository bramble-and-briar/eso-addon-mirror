-- ErrorCatcherStallUtils.lua: long frames, counted and worded (pure)
--
-- A frame's whole time is the time from one frame to the next: the game's own work (drawing, the network,
-- loading) and the add-ons' together. The add-ons' time in a frame says how much of it was add-on code; the
-- rest was the game's. Long frames that follow each other closely are one run, which is what a player sees
-- as a stutter or a freeze. The record keeps the last runs, each changed in place while it lasts, so a
-- freeze that ends the UI load leaves its run behind.
local StallUtils = {}

-- A frame whose whole time is this long is a long frame, ms.
StallUtils.LONG_MS = 100
-- The two steps above it that are counted, ms.
StallUtils.LONGER_MS = 250
StallUtils.SECOND_MS = 1000
-- Long frames no further apart than this are one run, ms.
StallUtils.GAP_MS = 2000
-- A run goes into the record once its longest frame reaches LONGER_MS or it holds this many long frames.
StallUtils.KEEP_FRAMES = 3
-- A run is a line when its longest frame reaches this, or its long frames this much together, ms.
StallUtils.LINE_MS = 500
StallUtils.LINE_SUM_MS = 1000
-- Runs the record keeps; the oldest goes first.
StallUtils.MAX_RUNS = 6
-- Loading, and this long after an arrival, are no frames of play, ms.
StallUtils.ARRIVAL_MS = 20000
-- The add-ons' share of a long frame's time from which it reads as theirs, and below which as the game's.
StallUtils.MOSTLY_SHARE = 0.5
StallUtils.PART_SHARE = 0.1

local HEADING = "a frame's whole time, the game's own work included; loading and the 20 s after an arrival left out"

---@param milliseconds number
---@return string
local function Ms(milliseconds)
    return string.format("%d", math.floor(milliseconds + 0.5))
end

---What the record keeps of a UI load's long frames.
---@return ErrorCatcherLongFrames
function StallUtils.NewTally()
    return { n100 = 0, n250 = 0, n1000 = 0, runs = {} }
end

---A run that begins. Its keys are short: it is saved with the record.
---@param age number Seconds into the UI load
---@param scene string The scene up as it began
---@return ErrorCatcherLongRun
function StallUtils.NewRun(age, scene)
    return { a = age, n = 0, hi = 0, sum = 0, d = 0, scene = scene }
end

---Take one long frame into a run.
---@param run ErrorCatcherLongRun
---@param whole number The frame's whole time, ms
---@param addon number|nil The add-ons' time in it, ms; nil where the game gives none
function StallUtils.Add(run, whole, addon)
    run.n = run.n + 1
    run.sum = run.sum + whole
    if addon then
        run.add = (run.add or 0) + addon
    end
    if whole > run.hi then
        run.hi, run.hiAdd = whole, addon
    end
end

---Count one long frame of play.
---@param tally ErrorCatcherLongFrames
---@param whole number
---@param addon number|nil
---@param age number Seconds into the UI load
---@param scene string
function StallUtils.Count(tally, whole, addon, age, scene)
    tally.n100 = tally.n100 + 1
    if whole >= StallUtils.LONGER_MS then
        tally.n250 = tally.n250 + 1
    end
    if whole >= StallUtils.SECOND_MS then
        tally.n1000 = tally.n1000 + 1
    end
    if whole > (tally.hi or 0) then
        tally.hi, tally.hiAge, tally.hiAdd, tally.hiScene = whole, age, addon, scene
    end
end

---Whether a run goes into the record.
---@param run ErrorCatcherLongRun
---@return boolean
function StallUtils.Keeps(run)
    return run.hi >= StallUtils.LONGER_MS or run.n >= StallUtils.KEEP_FRAMES
end

---Whether a run that is over is a line.
---@param run ErrorCatcherLongRun
---@return boolean
function StallUtils.IsLine(run)
    return run.hi >= StallUtils.LINE_MS or run.sum >= StallUtils.LINE_SUM_MS
end

---Put a run on the list the record keeps, letting go of the oldest past the cap.
---@param runs ErrorCatcherLongRun[]
---@param run ErrorCatcherLongRun
function StallUtils.Push(runs, run)
    runs[#runs + 1] = run
    while #runs > StallUtils.MAX_RUNS do
        table.remove(runs, 1)
    end
end

---Whose time long frames were, by the add-ons' share of it; nil where the game gives no add-on time.
---@param addon number|nil
---@param whole number
---@return string|nil
function StallUtils.Share(addon, whole)
    if type(addon) ~= "number" or whole <= 0 then
        return nil
    end
    local share = addon / whole
    if share >= StallUtils.MOSTLY_SHARE then
        return "mostly add-on code"
    elseif share >= StallUtils.PART_SHARE then
        return "add-on code in part"
    end
    return "the game's own work"
end

---A run in words.
---@param run ErrorCatcherLongRun
---@return string
function StallUtils.RunWords(run)
    local one = run.n == 1
    local words = one and string.format("1 of %s ms", Ms(run.hi))
        or string.format("%d of %d ms or more within %.1f s, the longest %s ms, %s ms in all", run.n, StallUtils.LONG_MS,
            (type(run.d) == "number" and run.d or 0) / 1000, Ms(run.hi), Ms(run.sum))
    local verdict = StallUtils.Share(run.add, run.sum)
    if not verdict then
        return words .. "; the game gives no add-on time for " .. (one and "it" or "them")
    end
    return words .. string.format("; add-on code took %s ms of %s (%s)", Ms(run.add), one and "it" or "them", verdict)
end

---The long frames counted, in words.
---@param tally ErrorCatcherLongFrames
---@return string
function StallUtils.Words(tally)
    local parts = {}
    local count = type(tally.n100) == "number" and tally.n100 or 0
    if count == 0 then
        parts[1] = string.format("none of %d ms or more", StallUtils.LONG_MS)
    else
        parts[1] = string.format("%d of %d ms or more, %d of them %d ms or more, %d a second or more", count, StallUtils.LONG_MS,
            type(tally.n250) == "number" and tally.n250 or 0, StallUtils.LONGER_MS, type(tally.n1000) == "number" and tally.n1000 or 0)
        if type(tally.hi) == "number" then
            parts[2] = string.format("the longest %s ms (%d s in, scene %s%s)", Ms(tally.hi), type(tally.hiAge) == "number" and tally.hiAge or 0,
                tostring(tally.hiScene or "?"), type(tally.hiAdd) == "number" and string.format("; add-on code %s ms of it", Ms(tally.hiAdd)) or "")
        end
    end
    if type(tally.loadHi) == "number" then
        parts[#parts + 1] = string.format("the longest while loading or arriving %s ms (%d s in)", Ms(tally.loadHi),
            type(tally.loadHiAge) == "number" and tally.loadHiAge or 0)
    end
    return table.concat(parts, "; ")
end

---The long frames as they stand, for a line asked for by hand.
---@param tally ErrorCatcherLongFrames
---@return string
function StallUtils.Describe(tally)
    return string.format("long frames this UI load (%s): %s", HEADING, StallUtils.Words(tally))
end

---What a record kept of its long frames, as lines; none for a record that kept nothing of them.
---@param record ErrorCatcherSessionRecord
---@return string[]
function StallUtils.RecordLines(record)
    local tally = record.long
    if type(tally) ~= "table" then
        return {}
    end
    local lines = { string.format("its long frames (%s): %s", HEADING, StallUtils.Words(tally)) }
    local runs = {}
    if type(tally.runs) == "table" then
        for index = #tally.runs, 1, -1 do
            local run = tally.runs[index]
            if type(run) == "table" and type(run.n) == "number" and type(run.hi) == "number" and type(run.sum) == "number" then
                runs[#runs + 1] = string.format("%d s in, scene %s: %s", type(run.a) == "number" and run.a or 0, tostring(run.scene or "?"), StallUtils.RunWords(run))
            end
        end
    end
    if #runs > 0 then
        lines[#lines + 1] = "its last runs of long frames, newest first: " .. table.concat(runs, " < ")
    end
    return lines
end

---The last run a record kept, in words short enough to keep with a crash; nil for a record that kept
---nothing of its long frames.
---@param record ErrorCatcherSessionRecord
---@return string|nil
function StallUtils.LastRunWords(record)
    local tally = record.long
    if type(tally) ~= "table" then
        return nil
    end
    local run = type(tally.runs) == "table" and tally.runs[#tally.runs] or nil
    if type(run) ~= "table" or type(run.n) ~= "number" or type(run.hi) ~= "number" or type(run.sum) ~= "number" then
        return "no run of them kept"
    end
    local before = type(record.age) == "number" and type(run.a) == "number" and math.max(0, record.age - run.a) or 0
    return string.format("the last run began %d s before that save, scene %s: %s", before, tostring(run.scene or "?"), StallUtils.RunWords(run))
end

ErrorCatcher.StallUtils = StallUtils
