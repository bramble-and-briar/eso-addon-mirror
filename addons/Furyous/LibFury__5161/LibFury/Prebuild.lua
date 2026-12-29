-- Work done ahead of time or a little later: windows built before they are first opened, and jobs that wait
-- until you have arrived.

local L = LibFury

-- Windows built ahead of time, a little at a time. L.Prebuild(steps) takes a list of functions that
-- build one window, in order.
do
    local WEEK = 7 * 24 * 60 * 60
    local STEP_MS = 2
    local jobs = {}        -- windows to make ahead
    local first = {}       -- after-login jobs
    local seq = 0
    local armed = false
    local sorted = true
    local readyAt, firstAt = 0, 0

    local function UsedAt(key)
        local used = L.sv and L.sv.used
        local mine = used and used[GetCurrentCharacterId()]
        return mine and mine[key] or 0
    end
    local function NoteUse(key)
        local sv = L.sv
        if not sv then return end
        sv.used = sv.used or {}
        local id = GetCurrentCharacterId()
        sv.used[id] = sv.used[id] or {}
        sv.used[id][key] = GetTimeStamp()
    end
    -- Before the first step after a change: windows not opened lately leave the line (their own
    -- finish() still builds them on the first opening), the rest go in order.
    local function ByOrder(a, b)
        if a.order ~= b.order then return a.order < b.order end
        if a.usedAt ~= b.usedAt then return a.usedAt > b.usedAt end
        return a.seq < b.seq
    end
    local function Sort()
        sorted = true
        local now = GetTimeStamp()
        for i = #jobs, 1, -1 do
            local job = jobs[i]
            if job.key and not job.checked then
                job.checked = true
                job.usedAt = UsedAt(job.key)
                if now - job.usedAt > WEEK then table.remove(jobs, i) end
            end
        end
        table.sort(jobs, ByOrder)
    end
    local function FirstByOrder(a, b)
        if a.order ~= b.order then return a.order < b.order end
        return a.seq < b.seq
    end

    local function Tick()
        if not IsPlayerActivated() or IsUnitInCombat("player") then return end
        local now = GetFrameTimeMilliseconds()
        if first[1] then
            if now < firstAt then return end
            if first[1].fn() ~= true then table.remove(first, 1) end
            return
        end
        if now < readyAt then return end
        if not sorted then Sort() end
        local started = GetGameTimeMilliseconds()
        repeat
            local job = jobs[1]
            while job and job.n >= #job.steps do
                table.remove(jobs, 1)
                job = jobs[1]
            end
            if not job then
                EVENT_MANAGER:UnregisterForUpdate("LibFuryPrebuild")
                armed = false
                return
            end
            -- A step that answers true is not done yet and runs again.
            if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
        until GetGameTimeMilliseconds() - started >= STEP_MS
    end
    local function Arm()
        if armed or not IsPlayerActivated() then return end
        if not first[1] and not jobs[1] then return end
        armed = true
        EVENT_MANAGER:RegisterForUpdate("LibFuryPrebuild", 100, Tick)
    end
    -- Called once from LibFury's add-on loaded: after every loading screen the line waits again.
    function L.PrebuildListen()
        EVENT_MANAGER:RegisterForEvent("LibFuryPrebuild", EVENT_PLAYER_ACTIVATED, function()
            local now = GetFrameTimeMilliseconds()
            readyAt = now + 10000
            firstAt = now + 1000
            Arm()
        end)
    end
    function L.Prebuild(steps, opts)
        local key = opts
        local order = 5
        if type(opts) == "table" then
            key = opts.key
            order = opts.order or 5
        end
        seq = seq + 1
        local job = { steps = steps, n = 0, key = key, order = order, usedAt = 0, seq = seq }
        jobs[#jobs + 1] = job
        sorted = false
        -- A first call after the loading screen waits its 10 s too.
        if readyAt == 0 and IsPlayerActivated() then readyAt = GetFrameTimeMilliseconds() + 10000 end
        Arm()
        local noted = false
        return function()
            if key and not noted then
                noted = true
                NoteUse(key)
            end
            while job.n < #job.steps do
                if job.steps[job.n + 1]() ~= true then job.n = job.n + 1 end
            end
        end
    end
    function L.AfterLogin(fn, order)
        seq = seq + 1
        first[#first + 1] = { fn = fn, order = order or 5, seq = seq }
        table.sort(first, FirstByOrder)
        Arm()
    end
    -- Old stamps go at add-on loaded, so the saved list stays as small as the windows in use.
    function L.PrebuildTrim()
        local used = L.sv and L.sv.used
        if not used then return end
        local now = GetTimeStamp()
        for id, mine in pairs(used) do
            for key, at in pairs(mine) do
                if now - at > WEEK then mine[key] = nil end
            end
            if next(mine) == nil then used[id] = nil end
        end
    end
end

-- True when the player just asked for what is happening: a mouse click in the last 1.5 s while no chat
-- line is being typed, or a slash command typed right now (the game's DoCommand is on the call stack).
L.clickedAt = -100000
function L.AskedFor()
    if GetFrameTimeMilliseconds() - L.clickedAt <= 1500 then
        return not CHAT_SYSTEM:IsTextEntryOpen()
    end
    return zo_strfind(debug.traceback(), "DoCommand", 1, true) ~= nil
end
