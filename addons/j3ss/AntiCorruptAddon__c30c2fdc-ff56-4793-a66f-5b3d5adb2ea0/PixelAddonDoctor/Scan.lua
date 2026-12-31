-- Measures how much time each add-on takes, using the game's own script profiler.
local PAD = PixelAddonDoctor
local UPDATE = PAD.name .. "Scan"
local FREEZE = PAD.name .. "Freeze"

local FREEZE_WINDOW = 15000      -- restart the recording this often while waiting for a freeze
local FREEZE_GIVE_UP = 300000    -- stop waiting after 5 minutes
local FREEZE_FRAMES = 40         -- how many frames around the freeze to look at
local RECORDS_PER_TICK = 15000
local MS_PER_TICK = 6

PAD.freezes = 0
PAD.job = nil     -- { kind, phase = "record" | "read", ... } while something is running
local loading = true
local quietUntil = 0

local function Available()
    return StartScriptProfiler and StopScriptProfiler and GetScriptProfilerNumFrames
        and GetScriptProfilerRecordInfo and GetScriptProfilerClosureInfo and true or false
end

local function EndJob()
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    PAD.job = nil
end

local function StartRecording(job)
    StartScriptProfiler()
    -- If old frames are still in there, skip them.
    job.base = GetScriptProfilerNumFrames()
    job.recordStart = GetGameTimeMilliseconds()
end

---------------------------------------------------------------------------
-- Reading the recording, a little per frame so reading does not lag you too
---------------------------------------------------------------------------
local function BeginReading(job)
    StopScriptProfiler()
    job.phase = "read"
    job.last = GetScriptProfilerNumFrames()
    job.first = (job.base or 0) + 1
    if job.kind == "freeze" then job.first = math.max(job.first, job.last - FREEZE_FRAMES + 1) end
    job.frame = job.first
    job.record = 1
    job.step = "load"
    job.count = nil
    job.data, job.caller, job.kinds, job.self, job.time = {}, {}, {}, {}, {}
    job.owner = {}         -- record -> closure id of the add-on function responsible, or false
    job.closures = {}      -- closure id -> { addon, name, where, ms }
    job.addons = {}
    job.total, job.worstTotal = 0, 0
    PAD.Changed()
end

local CLOSURE = SCRIPT_PROFILER_RECORD_DATA_TYPE_CLOSURE

local function Closure(job, id)
    local c = job.closures[id]
    if not c then
        local name, file, line = GetScriptProfilerClosureInfo(id)
        file = file or ""
        c = { ms = 0, addon = PAD.OwnerOfFile(file) or false,
            name = (name and name ~= "") and name or "unnamed function",
            where = (file:match("([^/]+)$") or file) .. ":" .. tostring(line or "?") }
        job.closures[id] = c
    end
    return c
end

-- Who pays for a record: the nearest add-on function in its chain of callers.
-- Game functions an add-on calls therefore count against that add-on.
local function OwnerOf(job, i)
    local owner = job.owner
    local at, depth = i, 0
    local found = false
    while at do
        if owner[at] ~= nil then found = owner[at] break end
        if job.kinds[at] == CLOSURE and Closure(job, job.data[at]).addon then found = job.data[at] break end
        at = job.caller[at]
        depth = depth + 1
        if depth > 500 then break end
    end
    at, depth = i, 0
    while at and owner[at] == nil and depth <= 500 do
        owner[at] = found
        at = job.caller[at]
        depth = depth + 1
    end
    return found
end

local function FinishFrame(job)
    local total = 0
    for name, ms in pairs(job.frameMs) do
        local a = job.addons[name]
        if not a then
            a = { sum = 0, worst = 0, stutters = 0 }
            job.addons[name] = a
        end
        a.sum = a.sum + ms
        if ms > a.worst then a.worst = ms end
        if ms >= PAD.limits.stutterMs then a.stutters = a.stutters + 1 end
        total = total + ms
    end
    job.total = job.total + total
    if total > job.worstTotal then job.worstTotal = total end
end

local function FinishScan(job)
    local frames = math.max(1, job.last - job.first + 1)
    local result = { kind = job.kind, frames = frames, addons = {}, totalAvg = job.total / frames,
        worstTotal = job.worstTotal, fps = job.fps or 0, frameMs = job.frameMsAvg or 0, freezeMs = job.freezeMs }
    for name, a in pairs(job.addons) do
        result.addons[name] = { avg = a.sum / frames, worst = a.worst, stutters = a.stutters, top = {} }
    end
    for _, c in pairs(job.closures) do
        if c.addon and c.ms > 0 and result.addons[c.addon] then
            table.insert(result.addons[c.addon].top, { name = c.name, where = c.where, ms = c.ms / frames })
        end
    end
    for _, a in pairs(result.addons) do
        table.sort(a.top, function(x, y) return x.ms > y.ms end)
        for i = #a.top, 4, -1 do a.top[i] = nil end
    end
    EndJob()
    if job.last < job.first then
        PAD.Say("The game gave no measurements. Try again, and make sure no other profiler add-on is running.")
        PAD.Changed()
        return
    end
    PAD.scan = result
    local list = PAD.Diagnose()
    local heaviest
    for _, p in ipairs(list) do
        if p.cost and (not heaviest or p.cost.worst > heaviest.cost.worst and result.kind == "freeze"
            or p.cost.avg > heaviest.cost.avg and result.kind == "lag") then heaviest = p end
    end
    if result.kind == "freeze" then
        if heaviest and heaviest.cost.worst >= PAD.limits.freezeMs then
            PAD.Say(string.format("Caught a %d ms freeze. %s used %d ms of it.", result.freezeMs, heaviest.title, heaviest.cost.worst))
        else
            PAD.Say(string.format("Caught a %d ms freeze, but add-ons only used %d ms of it. It was not an add-on.",
                result.freezeMs, result.worstTotal))
        end
    else
        PAD.Say(string.format("Done. %d FPS, all add-ons use %.1f ms per frame%s. Type /doctor for details.", result.fps,
            result.totalAvg, heaviest and string.format(", heaviest is %s (%.1f ms)", heaviest.title, heaviest.cost.avg) or ""))
    end
    PAD.Changed()
end

local function ReadSome(job)
    local started = GetGameTimeMilliseconds()
    local done = 0
    while done < RECORDS_PER_TICK do
        if job.frame > job.last then return FinishScan(job) end
        if not job.count then
            job.count = GetScriptProfilerFrameNumRecords(job.frame)
            job.record, job.step, job.frameMs = 1, "load", {}
            job.owner = {}
        end
        if job.record > job.count then
            job.record = 1
            if job.step == "load" then
                job.step = "charge"
            else
                FinishFrame(job)
                job.frame = job.frame + 1
                job.count = nil
            end
        else
            local i = job.record
            if job.step == "load" then
                local data, startNS, endNS, caller, kind = GetScriptProfilerRecordInfo(job.frame, i)
                local ms = (endNS - startNS) / 1000000
                job.data[i], job.caller[i], job.kinds[i] = data, caller, kind
                -- Own time only: take it away from whoever called it. The caller may come later in the list.
                job.self[i] = ms
                job.time[i] = ms
            else
                local caller = job.caller[i]
                if caller and caller <= job.count then job.self[caller] = job.self[caller] - job.time[i] end
            end
            job.record = i + 1
            if job.step == "charge" and job.record > job.count then
                for r = 1, job.count do
                    local id = OwnerOf(job, r)
                    if id then
                        local c = job.closures[id]
                        c.ms = c.ms + job.self[r]
                        job.frameMs[c.addon] = (job.frameMs[c.addon] or 0) + job.self[r]
                    end
                end
                done = done + job.count
            end
        end
        done = done + 1
        if done % 200 == 0 and GetGameTimeMilliseconds() - started >= MS_PER_TICK then return end
    end
end

---------------------------------------------------------------------------
-- Running
---------------------------------------------------------------------------
local function OnUpdate()
    local job = PAD.job
    if not job then return end
    if job.phase == "read" then return ReadSome(job) end

    local now = GetGameTimeMilliseconds()
    if job.kind == "lag" then
        job.ticks = job.ticks + 1
        local elapsed = now - job.recordStart
        if elapsed >= job.length then
            job.frameMsAvg = elapsed / job.ticks
            job.fps = math.floor(1000 / job.frameMsAvg + 0.5)
            BeginReading(job)
        end
    elseif not job.paused then
        if job.caught then
            BeginReading(job)
        elseif now - job.started > FREEZE_GIVE_UP then
            StopScriptProfiler()
            EndJob()
            PAD.Say("No freeze happened in 5 minutes, so I stopped watching.")
            PAD.Changed()
        elseif now - job.recordStart > FREEZE_WINDOW then
            StopScriptProfiler()
            StartRecording(job)
        end
    end
end

function PAD.Start(kind)
    if PAD.job then
        PAD.Say("Already busy. Type /doctor stop to cancel.")
        return false
    end
    if not Available() then
        PAD.Say("This version of the game does not offer lag measuring. Error and load checks still work.")
        return false
    end
    if IsScriptProfilerEnabled and IsScriptProfilerEnabled() then
        PAD.Say("Another profiler is already running. Stop that one first.")
        return false
    end
    if loading then return false end
    PAD.scan = nil
    PAD.job = { kind = kind, phase = "record", ticks = 0, length = PAD.sv.scanSeconds * 1000,
        started = GetGameTimeMilliseconds() }
    StartRecording(PAD.job)
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, OnUpdate)
    PAD.Changed()
    return true
end

function PAD.Stop()
    if not PAD.job then return end
    if PAD.job.phase == "record" and not PAD.job.paused then StopScriptProfiler() end
    EndJob()
    PAD.Say("Stopped.")
    PAD.Changed()
end

-- Text for the little badge and the window while something is running.
function PAD.Progress()
    local job = PAD.job
    if not job then return nil end
    if job.phase == "read" then
        local all = math.max(1, job.last - job.first + 1)
        return string.format("Working it out %d%%", (job.frame - job.first) / all * 100)
    elseif job.kind == "lag" then
        local left = job.length - (GetGameTimeMilliseconds() - job.recordStart)
        return string.format("Measuring... %ds", math.max(0, math.ceil(left / 1000)))
    end
    return job.paused and "Waiting for loading" or "Watching for a freeze"
end

-- Tiny always-on check: one comparison per frame.
local function WatchFrames()
    if loading then return end
    local delta = GetFrameDeltaMilliseconds()
    if delta < PAD.limits.freezeFrameMs then return end
    local now = GetGameTimeMilliseconds()
    if now < quietUntil then return end
    PAD.freezes = PAD.freezes + 1
    PAD.lastFreezeMs = delta
    local job = PAD.job
    if job and job.kind == "freeze" and job.phase == "record" and not job.paused
        and now - job.recordStart > delta + 1000 then
        job.caught = true
        job.freezeMs = delta
    end
    PAD.Changed()
end

function PAD.StartWatching()
    EVENT_MANAGER:RegisterForUpdate(FREEZE, 0, WatchFrames)
    EVENT_MANAGER:RegisterForEvent(FREEZE, EVENT_PLAYER_DEACTIVATED, function()
        loading = true
        local job = PAD.job
        if job and job.phase == "record" then
            StopScriptProfiler()
            if job.kind == "lag" then
                EndJob()
                PAD.Say("Loading screen, so I cancelled the lag check. Run it again.")
            else
                job.paused = true
            end
        end
    end)
    EVENT_MANAGER:RegisterForEvent(FREEZE, EVENT_PLAYER_ACTIVATED, function()
        loading = false
        -- The first seconds after loading always hitch, so ignore them.
        quietUntil = GetGameTimeMilliseconds() + 5000
        local job = PAD.job
        if job and job.paused then
            job.paused = false
            StartRecording(job)
        end
    end)
end
