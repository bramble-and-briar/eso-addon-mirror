-- ErrorCatcherStallActions.lua: long frames, whoever took the time
--
-- The add-ons' time in a frame (FrameActions) says nothing of a frame the game itself took long over: on
-- 2026-12-03 a console player saw long frames and then a crash, and the record held an add-on frame of 186 ms
-- at most. So the game's clock is read every frame as well, one call: the time since the frame before is
-- that frame's whole time. A frame of 100 ms or more is counted, with the add-ons' time in it beside it;
-- those that follow each other within two seconds are one run. A run goes into the record as soon as it is
-- worth keeping and is changed there in place, and on the trail once it is long enough for a line, so that
-- what a freeze leaves behind says when it began, in which scene, and whether add-on code or the game took
-- the time.
local StallActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local StallUtils = ErrorCatcher.StallUtils
local SessionActions = ErrorCatcher.SessionActions

local UPDATE_NAME = ErrorCatcher.name .. "_Stall"
local EVENT_NAMESPACE = ErrorCatcher.name .. "_Stall"
-- Lines for runs per UI load; the record goes on past them.
local MAX_LINES = 20
local LONG_MS = StallUtils.LONG_MS
local GAP_MS = StallUtils.GAP_MS

---@return ErrorCatcherStallState
local function Stall()
    return ErrorCatcher.state.stall
end

---@return ErrorCatcherLongFrames|nil
local function Tally()
    local record = ErrorCatcher.state.session.record
    return record and record.long or nil
end

---The run under way is over: a line if it was long enough.
---@param stall ErrorCatcherStallState
local function Close(stall)
    local run = stall.run
    stall.run = nil
    if not run or not StallUtils.IsLine(run) or stall.lines >= MAX_LINES then
        return
    end
    stall.lines = stall.lines + 1
    Log.Line("long frames: %s | from %d s after UI load%s, scene=%s, zone=%s; before it on the trail: %s", StallUtils.RunWords(run), run.a,
        stall.lines == MAX_LINES and " (the last such line of this UI load; the record goes on)" or "",
        tostring(run.scene), GameUtils.ZoneName(), stall.before or "nothing")
end

---A frame of LONG_MS or more.
---@param stall ErrorCatcherStallState
---@param whole number Its whole time, ms
---@param nowMs number The game's clock at its end, ms
local function OnLong(stall, whole, nowMs)
    local tally = Tally()
    local startMs = nowMs - whole
    if not (stall.playFromMs and startMs >= stall.playFromMs) then
        -- Loading or arriving: the game loads and every add-on works at once. The longest is kept, apart.
        if tally and whole > (tally.loadHi or 0) then
            tally.loadHi, tally.loadHiAge = whole, SessionActions.Age()
        end
        return
    end
    local addon = nil
    if stall.readLast then
        local ok, used = pcall(stall.readLast)
        if ok and type(used) == "number" then
            addon = used
        end
    end
    local run = stall.run
    if run and startMs - stall.runEndMs > GAP_MS then
        Close(stall)
        run = nil
    end
    if not run then
        local record = ErrorCatcher.state.session.record
        local trail = record and record.trail
        run = StallUtils.NewRun(SessionActions.Age(), GameUtils.SceneName())
        stall.run, stall.runStartMs, stall.kept, stall.noted = run, startMs, false, false
        stall.before = type(trail) == "table" and trail[#trail] or nil
    end
    StallUtils.Add(run, whole, addon)
    stall.runEndMs = nowMs
    run.d = nowMs - stall.runStartMs
    if not tally then
        return
    end
    StallUtils.Count(tally, whole, addon, SessionActions.Age(), run.scene)
    -- Into the record while it lasts, not when it is over: a freeze that ends the UI load never ends its run.
    if not stall.kept and StallUtils.Keeps(run) then
        stall.kept = true
        StallUtils.Push(tally.runs, run)
    end
    -- On the trail once it is long enough for a line, where it stands among the scenes shown; a hitch as a
    -- screen is built is left off it, since the trail holds twelve entries.
    if not stall.noted and StallUtils.IsLine(run) then
        stall.noted = true
        SessionActions.Note("long frames")
        SessionActions.RequestSave(true)
    end
end

---Every frame: the time since the frame before.
local function OnFrame()
    local stall = Stall()
    local nowMs = stall.readClock()
    if type(nowMs) ~= "number" then
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        Log.Line("long frames: the game gave no clock (%s); a frame's whole time is not read from here", tostring(nowMs))
        return
    end
    local lastMs = stall.lastMs
    stall.lastMs = nowMs
    if not lastMs then
        return
    end
    local whole = nowMs - lastMs
    if whole >= LONG_MS then
        OnLong(stall, whole, nowMs)
    elseif stall.run and nowMs - stall.runEndMs > GAP_MS then
        Close(stall)
    end
end

local function OnActivated()
    local stall = Stall()
    local nowMs = stall.readClock and stall.readClock()
    stall.playFromMs = type(nowMs) == "number" and nowMs + StallUtils.ARRIVAL_MS or nil
end

local function OnDeactivated()
    Stall().playFromMs = nil
end

---The long frames so far as a line, written nowhere; nil when none are read.
---@return string|nil
function StallActions.Describe()
    local tally = Tally()
    return tally and StallUtils.Describe(tally) or nil
end

---At this add-on's own load event, once the record of this UI load is there.
function StallActions.Start()
    local stall = Stall()
    stall.readClock = GameUtils.Global("GetGameTimeMilliseconds")
    stall.readLast = GameUtils.Global("GetTotalUserAddOnCPUTimeUsedLastFrameMS")
    if not stall.readClock then
        return
    end
    local record = ErrorCatcher.state.session.record
    if record then
        record.long = StallUtils.NewTally()
    end
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, GameUtils.Guard("Stall.OnFrame", OnFrame))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_ACTIVATED, GameUtils.Guard("Stall.OnActivated", OnActivated))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, GameUtils.Guard("Stall.OnDeactivated", OnDeactivated))
end

ErrorCatcher.StallActions = StallActions
