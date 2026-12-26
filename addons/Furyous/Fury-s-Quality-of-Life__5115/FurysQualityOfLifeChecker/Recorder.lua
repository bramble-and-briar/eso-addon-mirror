-- Fury's Addon Checker: the recorder of the Speed view, moved here from Fury's Performance Toolset with the same
-- counting. Recording: the game's own script profiler (StartScriptProfiler / StopScriptProfiler). While it runs, a
-- tiny update runs every frame, so every frame holds at least one record and the frames can be counted for the
-- frame rate. Nothing here runs until Record is pressed.

local C = FurysQualityOfLifeChecker
local S = C.S
local R = {}
C.Rec = R

local NAME = "FurysQualityOfLifeCheckerRec"
local MAX_RUNS = 10
local BUDGET_MS = 12            -- the most work in one frame while counting
local MAX_RECORDS = 150000      -- a frame with more records than this is read as a stream (DoBigFrame)
local CHUNK = 2000              -- a stream looks at the clock every this many records
local ORDER_SAMPLE = 5000       -- records checked before a frame is read as a stream
R.MAX_SECONDS = 300
local MAX_FUNCS = 200
local TOP_PER_SECOND = 3
local ARRIVED = "FurysQualityOfLifeChecker:arrived"

R.GAME = "@game"                -- the game UI's own Lua
R.GC = "@gc"                    -- garbage collection no addon set off

local CLOSURE = SCRIPT_PROFILER_RECORD_DATA_TYPE_CLOSURE
local CFUNCTION = SCRIPT_PROFILER_RECORD_DATA_TYPE_CFUNCTION
local GARBAGE = SCRIPT_PROFILER_RECORD_DATA_TYPE_GARBAGE_COLLECTION
local USER_EVENT = SCRIPT_PROFILER_RECORD_DATA_TYPE_USER_EVENT

local state = "idle"            -- idle, recording, counting
local run                       -- the run being made
local progress = 0

function R.State() return state end
function R.Progress() return progress end

-- A count in nanoseconds as milliseconds with one decimal.
local function R1(ms) return math.floor(ms * 10 + 0.5) / 10 end

-- Recording
-- Runs once every frame while recording. It does nothing: its record marks the frame.
local function FrameMark() end

-- kind "login": the first minute after a reload or login (Record a reload). It starts when you
-- arrive in the world, never during the load: the recorder slowed the load so much on a big setup
-- that the server dropped the connection (Error 303). The load itself is kept in Load times.
function R.Start(seconds, kind)
    if state == "recording" then
        C.Theme.Chat(S.ALREADY_RECORDING)
        return false
    elseif state == "counting" then
        C.Theme.Chat(S.STILL_COUNTING)
        return false
    elseif C.OtherRecorderBusy() then
        C.Theme.Chat(S.RECORDER_BUSY)
        return false
    end
    seconds = zo_clamp(zo_round(seconds or 60), 5, R.MAX_SECONDS)
    state = "recording"
    run = { time = GetTimeStamp(), kind = kind, want = seconds }
    StartScriptProfiler()
    -- a login recording begins the moment you arrive: mark it for the chart
    if kind == "login" then RecordScriptProfilerUserEvent(ARRIVED) end
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Mark", 0, FrameMark)
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Stop", seconds * 1000, R.Stop)
    C.Theme.Chat(string.format(S.RECORDING_N, seconds))
    C.Refresh()
    return true
end

function R.Stop()
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Stop")
    if state ~= "recording" then return end
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Mark")
    StopScriptProfiler()
    state = "counting"
    progress = 0
    C.Theme.Chat(S.COUNTING)
    R.Count()
    C.Refresh()
end

-- Names: which addon a file belongs to, and a function's name.
local closures = {}     -- record data index -> { name =, where =, addon = }
local cfuncs = {}       -- record data index -> name

local function Closure(index)
    local c = closures[index]
    if not c then
        local name, file, line = GetScriptProfilerClosureInfo(index)
        file = file or ""
        local folder, rest = file:match("[Aa][Dd][Dd][Oo][Nn][Ss]/([^/]+)/(.*)$")
        local addon = folder or R.GAME
        rest = rest or file:match("([^/]+)$") or file
        if name == nil or name == "" then name = "?" end
        c = { name = name, where = string.format("%s:%d", rest, line or 0), addon = addon }
        closures[index] = c
    end
    return c
end

local function CFunction(index)
    local name = cfuncs[index]
    if not name then
        name = GetScriptProfilerCFunctionInfo(index)
        if name == nil or name == "" then name = "?" end
        cfuncs[index] = name
    end
    return name
end

-- The addons' titles, from the game's add-on list (folder -> title without colors).
function R.Titles()
    local titles = {}
    local manager = GetAddOnManager()
    for i = 1, manager:GetNumAddOns() do
        local folder, title = manager:GetAddOnInfo(i)
        if folder and title and title ~= "" then titles[folder] = C.Theme.PlainText(title) end
    end
    return titles
end

-- Counting
-- One frame's records, reused for every frame.
local rIdx, rKind, rDur, rPar, rOwn, rOwnTime = {}, {}, {}, {}, {}, {}

local count   -- the counting in progress

local function Slot(t, key)
    local v = t[key]
    if not v then
        v = { own = 0, incl = 0 }
        t[key] = v
    end
    return v
end

-- The second of the run a time falls in (1 = the first second).
local function SecondOf(c, ns)
    return math.floor((ns - c.t0) / 1e9) + 1
end

local function SecondRow(c, sec)
    local row = c.secs[sec]
    if not row then
        row = { frames = 0, lua = 0, long = 0, addons = {}, fns = {} }
        c.secs[sec] = row
        if sec > c.maxSec then c.maxSec = sec end
    end
    return row
end

-- One record's own time goes to its addon, its function and its second.
local function Account(c, srow, sec, kind, data, owner, own)
    if own < 0 then own = 0 end
    if kind ~= USER_EVENT then
        local key = owner or (kind == GARBAGE and R.GC or R.GAME)
        Slot(c.addons, key).incl = Slot(c.addons, key).incl + own
        srow.addons[key] = (srow.addons[key] or 0) + own
        srow.lua = srow.lua + own
        c.total = c.total + own
    end
    if kind == CLOSURE then
        local cl = Closure(data)
        local a = Slot(c.addons, cl.addon)
        a.own = a.own + own
        local f = c.funcs[data]
        if not f then
            f = { c = cl, calls = 0, own = 0 }
            c.funcs[data] = f
        end
        f.calls = f.calls + 1
        f.own = f.own + own
        srow.fns[data] = (srow.fns[data] or 0) + own
    elseif kind == CFUNCTION then
        local fkey = "f" .. data .. "|" .. tostring(owner or R.GAME)
        local f = c.funcs[fkey]
        if not f then
            f = { cname = CFunction(data), owner = owner or R.GAME, calls = 0, own = 0 }
            c.funcs[fkey] = f
        end
        f.calls = f.calls + 1
        f.own = f.own + own
        srow.fns[fkey] = (srow.fns[fkey] or 0) + own
    elseif kind == GARBAGE then
        local a = Slot(c.addons, R.GC)
        a.own = a.own + own
    elseif kind == USER_EVENT then
        if GetScriptProfilerUserEventInfo(data) == ARRIVED then c.arrived = sec end
    end
end

-- A frame starts: the frame before ends where this one starts, and the frame joins its second.
local function OpenFrame(c, fStart)
    if not c.t0 then c.t0 = fStart end
    if c.lastStart then
        local long = fStart - c.lastStart
        local prev = SecondRow(c, SecondOf(c, c.lastStart))
        if long > prev.long then prev.long = long end
    end
    c.lastStart = fStart
    local sec = SecondOf(c, fStart)
    local srow = SecondRow(c, sec)
    srow.frames = srow.frames + 1
    return srow, sec
end

-- A big frame is read as a stream: one pass with a small stack of the calls that are still open, so
-- nothing of the frame is held and it can pause after any record.
local sRec, sKind, sData, sOwner, sOwn = {}, {}, {}, {}, {}

local function OrderHolds(fi, n)
    for i = 1, math.min(n, ORDER_SAMPLE) do
        local _, _, _, parent = GetScriptProfilerRecordInfo(fi, i)
        if parent and parent >= i then return false end
    end
    return true
end

-- Returns true when the frame is done, false when it goes on in the next step.
local function DoBigFrame(c, fi, n)
    local b = c.big
    if not b then
        local _, startNS = GetScriptProfilerRecordInfo(fi, 1)
        local srow, sec = OpenFrame(c, startNS)
        b = { i = 1, sp = 0, srow = srow, sec = sec, fEnd = startNS }
        c.big = b
    end
    local srow, sec, sp, i, fEnd = b.srow, b.sec, b.sp, b.i, b.fEnd
    while i <= n do
        local data, startNS, endNS, parent, kind = GetScriptProfilerRecordInfo(fi, i)
        local dur = endNS - startNS
        if endNS > fEnd then fEnd = endNS end
        -- the calls that ended before this one began leave the stack
        while sp > 0 and sRec[sp] ~= parent do
            Account(c, srow, sec, sKind[sp], sData[sp], sOwner[sp] or nil, sOwn[sp])
            sp = sp - 1
        end
        local owner = false
        if sp > 0 then
            owner = sOwner[sp]
            sOwn[sp] = sOwn[sp] - dur
        elseif parent then
            c.loose = c.loose + 1   -- its caller was not open: counted as a call of its own
        end
        if kind == CLOSURE then
            local addon = Closure(data).addon
            if addon ~= R.GAME then owner = addon end
        end
        sp = sp + 1
        sRec[sp], sKind[sp], sData[sp], sOwner[sp], sOwn[sp] = i, kind, data, owner, dur
        i = i + 1
        if i % CHUNK == 0 and GetGameTimeMilliseconds() >= c.untilMs then break end
    end
    if i <= n then
        b.i, b.sp, b.fEnd = i, sp, fEnd
        return false
    end
    while sp > 0 do
        Account(c, srow, sec, sKind[sp], sData[sp], sOwner[sp] or nil, sOwn[sp])
        sp = sp - 1
    end
    c.lastEnd = fEnd
    c.records = c.records + n
    c.big = nil
    return true
end

-- The addon that owns record i: the nearest addon function up the chain of callers.
local function OwnerOf(i, n)
    local j, depth = i, 0
    while j and depth < 256 do
        local cached = rOwn[j]
        if cached ~= nil then return cached end
        if rKind[j] == CLOSURE then
            local a = Closure(rIdx[j]).addon
            if a ~= R.GAME then return a end
        end
        local p = rPar[j]
        if p and (p < 1 or p > n) then p = nil end
        j, depth = p, depth + 1
    end
end

local function DoFrame(c, fi)
    local n = GetScriptProfilerFrameNumRecords(fi)
    if n == 0 then return true end
    if n > MAX_RECORDS then
        if c.big then return DoBigFrame(c, fi, n) end
        if c.order == nil then c.order = OrderHolds(fi, n) end
        if c.order then return DoBigFrame(c, fi, n) end
        c.cut = c.cut + 1
        n = MAX_RECORDS
    end
    local fStart, fEnd
    for i = 1, n do
        local index, startNS, endNS, parent, kind = GetScriptProfilerRecordInfo(fi, i)
        local dur = endNS - startNS
        rIdx[i], rKind[i], rDur[i], rPar[i], rOwn[i] = index, kind, dur, parent, nil
        rOwnTime[i] = dur
        if not fStart or startNS < fStart then fStart = startNS end
        if not fEnd or endNS > fEnd then fEnd = endNS end
    end
    -- own time: take each record's time off the record that called it
    for i = 1, n do
        local p = rPar[i]
        if p and p >= 1 and p <= n then rOwnTime[p] = rOwnTime[p] - rDur[i] end
    end

    local srow, sec = OpenFrame(c, fStart)
    c.lastEnd = fEnd

    for i = 1, n do
        local owner = OwnerOf(i, n)
        rOwn[i] = owner or false
        Account(c, srow, sec, rKind[i], rIdx[i], owner or nil, rOwnTime[i])
    end
    c.records = c.records + n
    return true
end

local function FuncName(f)
    if f.c then return string.format("%s (%s)", f.c.name, f.c.where), f.c.addon end
    return f.cname, f.owner
end

local function Finish(c)
    EVENT_MANAGER:UnregisterForUpdate(NAME .. "Count")
    -- the last frame lasts until its last record ended
    if c.lastStart then
        local prev = SecondRow(c, SecondOf(c, c.lastStart))
        local long = c.lastEnd - c.lastStart
        if long > prev.long then prev.long = long end
    end
    local NS = 1e6   -- ns per ms
    local titles = R.Titles()
    local function Title(key)
        if key == R.GAME then return S.GAME_UI end
        if key == R.GC then return S.GC end
        return titles[key] or key
    end

    -- per second: frames, Lua work, longest frame, the busiest addons and function
    local secs, busy = {}, {}
    for sec = 1, c.maxSec do
        local s = c.secs[sec] or { frames = 0, lua = 0, long = 0, addons = {}, fns = {} }
        local tops = {}
        for key, ns in pairs(s.addons) do
            tops[#tops + 1] = { key, ns }
            local b = busy[key]
            if not b or ns > b[2] then busy[key] = { sec, ns } end
        end
        table.sort(tops, function(a, b) return a[2] > b[2] end)
        local top = {}
        for i = 1, math.min(TOP_PER_SECOND, #tops) do
            top[i] = { k = tops[i][1], ms = R1(tops[i][2] / NS) }
        end
        local bestKey, bestNs
        for key, ns in pairs(s.fns) do
            if not bestNs or ns > bestNs then bestKey, bestNs = key, ns end
        end
        local fn
        if bestKey then fn = FuncName(c.funcs[bestKey]) end
        secs[sec] = { fps = s.frames, lua = R1(s.lua / NS), long = R1(s.long / NS),
                      top = top, fn = fn }
    end

    -- how often each addon's functions ran, and the game functions it called
    local calls = {}
    for _, f in pairs(c.funcs) do
        local owner = f.c and f.c.addon or f.owner
        calls[owner] = (calls[owner] or 0) + f.calls
    end
    local addons = {}
    for key, a in pairs(c.addons) do
        local b = busy[key]
        addons[#addons + 1] = { k = key, t = Title(key), own = R1(a.own / NS),
            incl = R1(a.incl / NS), bs = b and b[1] or 0, bms = b and R1(b[2] / NS) or 0, calls = calls[key] or 0 }
    end
    table.sort(addons, function(a, b) return a.incl > b.incl end)

    local all = {}
    for _, f in pairs(c.funcs) do all[#all + 1] = f end
    table.sort(all, function(a, b) return a.own > b.own end)
    local funcs = {}
    for i = 1, math.min(MAX_FUNCS, #all) do
        local f = all[i]
        local name, owner = FuncName(f)
        funcs[i] = { n = name, k = owner, calls = f.calls, own = R1(f.own / NS) }
    end

    -- the worst second: the lowest frame rate, leaving out the last second (cut short by the stop)
    local worst, worstFps
    for sec = 1, math.max(1, c.maxSec - 1) do
        local s = secs[sec]
        if s and s.fps > 0 and (not worstFps or s.fps < worstFps) then worst, worstFps = sec, s.fps end
    end

    run.seconds = c.maxSec
    run.total = R1(c.total / NS)
    run.worst, run.worstFps = worst or 0, worstFps or 0
    run.arrived = c.arrived
    run.records = c.records
    -- Frames that had to be cut (0 unless the stream check failed), and calls of a streamed frame
    -- whose caller was not open (0 when the records come in call order)
    run.cut = c.cut > 0 and c.cut or nil
    run.loose = c.loose > 0 and c.loose or nil
    local cut, fight = c.cut, IsUnitInCombat("player") and not IsGameCameraUIModeActive()
    run.titles = {}
    for _, a in ipairs(addons) do run.titles[a.k] = a.t end
    run.addons, run.funcs, run.secs = addons, funcs, secs
    run.version = C.version

    local runs = C.SV().runs
    table.insert(runs, 1, run)
    while #runs > MAX_RUNS do table.remove(runs) end
    C.SV().runId = nil   -- show the new run
    C.SV().compareId = 0
    run, count = nil, nil
    state = "idle"
    progress = 1
    C.Theme.Chat(S.DONE)
    if C.SV().releaseCheck == "recording" then C.ReleaseCheckDone() end
    if cut > 0 then C.Theme.Chat(string.format(S.CUT_FRAMES, cut)) end
    -- The window does not open (and take the mouse) in the middle of a fight. It opens when the fight
    -- is over.
    if fight then
        EVENT_MANAGER:RegisterForEvent(NAME .. "Show", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
            if inCombat then return end
            EVENT_MANAGER:UnregisterForEvent(NAME .. "Show", EVENT_PLAYER_COMBAT_STATE)
            C.ShowView("speed")
        end)
    else
        C.ShowView("speed")
    end
    C.Refresh()
end

local function Step()
    local c = count
    local untilMs = GetGameTimeMilliseconds() + BUDGET_MS
    c.untilMs = untilMs
    repeat
        if c.frame > c.frames then
            Finish(c)
            return
        end
        if DoFrame(c, c.frame) then c.frame = c.frame + 1 end
    until GetGameTimeMilliseconds() >= untilMs
    progress = (c.frame - 1) / math.max(1, c.frames)
    C.SpeedStatus()
end

function R.Count()
    closures, cfuncs = {}, {}
    count = { frame = 1, frames = GetScriptProfilerNumFrames(), addons = {}, funcs = {}, secs = {}, maxSec = 0,
              total = 0, records = 0, cut = 0, loose = 0 }
    EVENT_MANAGER:RegisterForUpdate(NAME .. "Count", 0, Step)
end

-- Saved runs
function R.Runs() return C.SV().runs end

function R.Find(id)
    for _, r in ipairs(C.SV().runs) do
        if r.time == id then return r end
    end
end

-- The run the window shows: the picked one, else the newest.
function R.Shown()
    local sv = C.SV()
    return (sv.runId and R.Find(sv.runId)) or sv.runs[1]
end

-- "Login 2:01 AM" / "Recording 2:01 AM", with the date when it is not today.
function R.Label(r)
    local word = r.kind == "login" and S.RUN_LOGIN or S.RUN_MANUAL
    return word .. " " .. C.Theme.DateTime(r.time)
end

function R.Delete(id)
    local runs = C.SV().runs
    for i = #runs, 1, -1 do
        if runs[i].time == id then table.remove(runs, i) end
    end
end

-- Fury's Performance Toolset, which this recorder came from, uses the same game recorder. While it records, this one
-- waits: two recordings at once would spoil both.
function C.OtherRecorderBusy()
    local other = rawget(_G, "FurysPerformanceToolset")
    local rec = type(other) == "table" and other.Rec
    return type(rec) == "table" and type(rec.State) == "function" and rec.State() ~= "idle"
end

-- Records with the length set in the Speed view, or stops a recording: the Record button, the key binding.
function C.RecordOrStop()
    if R.State() == "recording" then
        R.Stop()
    else
        R.Start(C.SV().recordSeconds, "manual")
    end
end

-- Record a reload: the next load is timed (Load times) and the first seconds after you arrive are recorded.
-- It never reloads without asking.
function C.RecordReload()
    if state == "recording" then
        C.Theme.Chat(S.ALREADY_RECORDING)
    elseif state == "counting" then
        C.Theme.Chat(S.STILL_COUNTING)
    elseif C.OtherRecorderBusy() then
        C.Theme.Chat(S.RECORDER_BUSY)
    else
        C.Theme.Confirm(S.RELOAD_TITLE, S.RELOAD_TEXT, S.RELOAD_YES, function()
            C.SV().recordAfterLoad = true
            C.SetOn("load", true)
            ReloadUI("ingame")
        end)
    end
end
