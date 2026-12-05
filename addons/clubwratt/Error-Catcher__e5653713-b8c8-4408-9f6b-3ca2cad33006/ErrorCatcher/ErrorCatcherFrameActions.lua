-- ErrorCatcherFrameActions.lua: how much of each frame the add-ons take
--
-- A console allows every add-on together a number of milliseconds of each frame; when they run out the game
-- stops running add-on code until the next frame. The first seconds in the world are when every add-on works
-- at once, so that is where the limit would be met. This reads the time used in the frame under way at this
-- add-on's files, at its load event and at the load event of every add-on after it, which gives those
-- add-ons a figure each; and then, every frame for as long as the UI lives, the time the frame before took.
-- The longest frame goes into the record SessionActions keeps, so it survives a UI load that ends early.
local FrameActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local FrameUtils = ErrorCatcher.FrameUtils
local SessionActions = ErrorCatcher.SessionActions

local UPDATE_NAME = ErrorCatcher.name .. "_Frame"
local EVENT_NAMESPACE = ErrorCatcher.name .. "_Frame"
-- Frame lines per UI load, and lines for the game's own notice.
local MAX_LINES = 12
local MAX_NOTICE_LINES = 5
-- Add-ons recorded as loading after this one.
local MAX_LOADED = 400
-- While the arrival lasts, a pool reading this far above the record's highest takes its place, MB.
local POOL_STEP_MB = 0.5
-- A smaller figure at an add-on's load event is counted, not named.
local MIN_ADDON_MS = 5
local MAX_LINE_CHARS = 220

---@return ErrorCatcherFrameState
local function Frame()
    return ErrorCatcher.state.frame
end

---The time the add-ons have used of the frame under way; nil when the game gives none.
---@return number|nil
local function UsedNow()
    local used = GameUtils.Read("GetTotalUserAddOnCPUTimeUsedNowMS")
    return type(used) == "number" and used or nil
end

---Where the player is and what was last done, to end a line with.
---@return string
local function Where()
    local record = ErrorCatcher.state.session.record
    local trail = record and record.trail
    local last = type(trail) == "table" and trail[#trail] or nil
    return string.format("zone=%s scene=%s; last on the trail: %s", GameUtils.ZoneName(), GameUtils.SceneName(),
        type(last) == "string" and last or "nothing")
end

---Put the frames so far into the record.
local function Keep()
    local frame = Frame()
    local record = ErrorCatcher.state.session.record
    if not record then
        return
    end
    local stats = frame.stats
    record.frameBudget = frame.budget
    record.frameHigh, record.frameHighAge = stats.high, stats.highAge
    record.frameSum, record.frameCount, record.frameSlow = stats.sum, stats.count, stats.slow
    -- The sums are as of now, which the UI load after says with them.
    record.frameKeptAge = SessionActions.Age()
end

---The add-on pool, read every frame while the arrival lasts: the readings every five seconds miss what rises
---and falls between two of them, and a UI load the game ends seconds in leaves only what the record holds
---(2026-12-01, console: add-ons switched off six seconds into a login, the last reading 27.5 of 100 MB).
---@param frame ErrorCatcherFrameState
-- Guarded once: this runs every frame.
local onPool = nil

local function ReadPool(frame)
    local ok, pool = pcall(frame.readPool)
    if not ok or type(pool) ~= "number" then
        frame.readPool = nil
        return
    end
    local record = ErrorCatcher.state.session.record
    if record and (type(record.high) ~= "number" or pool >= record.high + POOL_STEP_MB) then
        record.high, record.highAge = pool, SessionActions.Age()
    end
    -- After the record took the reading: a collection, when the pool stands far above where the last left it.
    onPool = onPool or GameUtils.Guard("Who.OnPool", ErrorCatcher.WhoActions.OnPool)
    onPool(pool)
end

---Every frame: what the frame before took.
local function OnFrame()
    local frame = Frame()
    -- A reading of an add-on's callback left under way (the callback raised) is let go with the frame.
    ErrorCatcher.state.who.calls.active = nil
    if frame.readPool and not frame.arrivalWritten then
        ReadPool(frame)
    end
    local ok, used = pcall(frame.readLast)
    if not ok or type(used) ~= "number" then
        -- Once: a figure the game does not give is not asked for again, and nothing more is worded of it.
        EVENT_MANAGER:UnregisterForUpdate(UPDATE_NAME)
        frame.readLast = nil
        Log.Line("add-on time: the game gave no figure for the frame before (%s); frames are not followed from here", tostring(used))
        return
    end
    -- The first reading is of the frame this add-on's load event came in, which is the add-ons loading and
    -- no frame of play: it is kept apart, so that it neither counts as the longest nor quiets the lines.
    if not frame.loadFrameRead then
        frame.loadFrameRead = true
        frame.loadFrame = used
        local record = ErrorCatcher.state.session.record
        if record then
            record.frameLoad = used
        end
        if frame.loadFrameOwed then
            frame.loadFrameOwed = false
            Log.Line("add-on time while the add-ons loaded: the frame this add-on's load event came in took %s ms in all", FrameUtils.Ms(used))
        end
        return
    end
    local stats = frame.stats
    if FrameUtils.Step(stats, used) then
        -- A frame longer than any before it, which is rare: the clock is read, and the record takes one long
        -- enough to matter.
        stats.highAge = SessionActions.Age()
        if used >= FrameUtils.NOTE_MS then
            Keep()
        end
    end
    -- A long frame is a line whether or not it is the longest: one number compared on every other frame.
    if used < frame.lineFloor or frame.lines >= MAX_LINES or not FrameUtils.IsLine(used, frame.budget, frame.written) then
        return
    end
    frame.lines = frame.lines + 1
    if used > frame.written then
        frame.written = used
    end
    Keep()
    Log.Line("add-ons took %s%s ms of one frame, %d s after UI load%s | %s", FrameUtils.Ms(used),
        frame.budget and (" of the " .. FrameUtils.Ms(frame.budget)) or "", SessionActions.Age(),
        frame.lines == MAX_LINES and " (the last such line of this UI load)" or "", Where())
    SessionActions.RequestSave(true)
end

---The game's notice that the add-ons' time in a frame ran out, read off the Lua error event; whether it
---comes that way, and with a trace, is for the first one on record to show. A frame near what the game
---allows is a line either way.
---@param text any
---@return boolean taken The text was that notice
function FrameActions.OnNotice(text)
    local budget = FrameUtils.ParseNotice(text)
    if not budget then
        return false
    end
    local frame = Frame()
    frame.limit = frame.limit + 1
    local record = ErrorCatcher.state.session.record
    if record then
        record.frameLimit = frame.limit
    end
    local where = Where()
    SessionActions.Note("ADD-ON TIME LIMIT REACHED")
    if frame.limit <= MAX_NOTICE_LINES then
        local now = UsedNow()
        Log.Line("THE ADD-ON TIME LIMIT WAS REACHED: the %d ms of one frame ran out and the game ran no more add-on code in it, %d s after UI load (time #%d this UI load%s); %s ms used so far of the frame this line is written in; so far %s | %s",
            budget, SessionActions.Age(), frame.limit, frame.limit == MAX_NOTICE_LINES and ", the last written" or "",
            now and FrameUtils.Ms(now) or "?", FrameUtils.Words(frame.stats, frame.budget), where)
    end
    Keep()
    SessionActions.RequestSave(true)
    return true
end

---At file scope, before anything else of this add-on runs: what the game allows, and what the add-ons
---loaded before this one have used of the frame under way.
function FrameActions.Begin()
    local frame = Frame()
    local budget = GameUtils.Read("GetTotalUserAddOnCPUTimeAvailableEachFrameMS")
    frame.budget = type(budget) == "number" and budget > 0 and budget or nil
    frame.lineFloor = (frame.budget or FrameUtils.DEFAULT_BUDGET_MS) * FrameUtils.LINE_SHARE
    frame.atFileScope = UsedNow()
end

---At this add-on's own load event: the frame under way so far, then every frame.
function FrameActions.Start()
    local frame = Frame()
    frame.atLoad = UsedNow()
    frame.lastLoad = frame.atLoad
    frame.readLast = GameUtils.Global("GetTotalUserAddOnCPUTimeUsedLastFrameMS")
    frame.readPool = GameUtils.Global("GetTotalUserAddOnMemoryPoolUsageMB")
    if not frame.readLast then
        -- One line, and only where the game allows a time at all: a client without the limit has nothing to follow.
        if frame.budget then
            Log.Line("add-on time: the game gives no figure for the frame before; frames are not followed")
        end
        return
    end
    EVENT_MANAGER:RegisterForUpdate(UPDATE_NAME, 0, GameUtils.Guard("Frame.OnFrame", OnFrame))
    EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, EVENT_PLAYER_DEACTIVATED, GameUtils.Guard("Frame.OnDeactivated", Keep))
end

---At the load event of an add-on after this one: what the frame under way gained since the event before.
---@param addonName any
function FrameActions.OnOtherLoaded(addonName)
    local frame = Frame()
    local now = UsedNow()
    if not now then
        return
    end
    if #frame.byAddon < MAX_LOADED then
        frame.byAddon[#frame.byAddon + 1] = { name = tostring(addonName), ms = FrameUtils.Between(frame.lastLoad, now) }
    end
    frame.lastLoad = now
end

---On entering the world, once: the time the add-ons took while they loaded.
function FrameActions.WriteLoad()
    local frame = Frame()
    if frame.loadWritten or not (frame.atFileScope or frame.atLoad or frame.lastLoad) then
        return
    end
    frame.loadWritten = true
    local function Figure(value)
        return type(value) == "number" and FrameUtils.Ms(value) or "?"
    end
    -- The world can be entered before the first frame after this add-on's load event has been read (2026-12-01,
    -- console: one login of two). The figure then gets a line of its own when it comes.
    local known = type(frame.loadFrame) == "number"
    frame.loadFrameOwed = not known and frame.readLast ~= nil
    Log.Line("add-on time while the add-ons loaded%s: %s ms in the frame under way when this add-on's files ran, %s at its load event, %s%s",
        frame.budget and string.format(", of %s ms allowed a frame", FrameUtils.Ms(frame.budget)) or "",
        Figure(frame.atFileScope), Figure(frame.atLoad),
        #frame.byAddon > 0 and (Figure(frame.lastLoad) .. " at the last add-on's") or "and no add-on loaded after it",
        known and string.format("; the frame its load event came in took %s in all", FrameUtils.Ms(frame.loadFrame)) or "")
    -- The first line holds the add-ons that took most; the rest is detail.
    for index, line in ipairs(FrameUtils.ByAddonLines(frame.byAddon, MIN_ADDON_MS, MAX_LINE_CHARS)) do
        if index == 1 or Log.DetailOn() then
            Log.Line("%s", line)
        end
    end
end

---Some seconds into the world, once: the frames of the arrival, when every add-on works at once.
function FrameActions.WriteArrival()
    local frame = Frame()
    if frame.arrivalWritten or not frame.readLast then
        return
    end
    frame.arrivalWritten = true
    Keep()
    local record = ErrorCatcher.state.session.record
    if record and type(record.high) == "number" then
        Log.Line("the add-on pool over the same stretch, read every frame: highest %.1f MB, %d s after UI load", record.high,
            type(record.highAge) == "number" and record.highAge or 0)
    end
    Log.Line("the add-ons' frames, from this add-on's load event to %d s after UI load: %s", SessionActions.Age(), FrameUtils.Words(frame.stats, frame.budget))
end

---The frames so far as a line, written nowhere; nil on a client that has no add-on time to give.
---@return string|nil
function FrameActions.Describe()
    local frame = Frame()
    if not frame.readLast then
        return frame.budget and "the add-ons' frames: the game gives no figure for them here" or nil
    end
    return string.format("the add-ons' frames this UI load: %s; the limit was reached %d time%s", FrameUtils.Words(frame.stats, frame.budget),
        frame.limit, frame.limit == 1 and "" or "s")
end

ErrorCatcher.FrameActions = FrameActions
