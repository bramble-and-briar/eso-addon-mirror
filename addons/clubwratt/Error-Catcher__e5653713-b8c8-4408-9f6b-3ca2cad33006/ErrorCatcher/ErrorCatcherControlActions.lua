-- ErrorCatcherControlActions.lua: how many controls the UI holds, and which windows they are under
--
-- A control is never destroyed once built: a screen that builds new ones each time it opens, or a list that
-- never reuses its rows, only ever adds. Controls are the game's own memory, outside the add-on pool and
-- the Lua heap, so the pool can stand at half while the game runs out. This counts every control under
-- GuiRoot a slice per frame, some time after the world is entered and every few minutes from then: the
-- first count names the largest top-level windows, a later one is a line when a thousand more were built
-- and names the windows that grew. The count goes into the record, so the last one saved survives a crash.
local ControlActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local ControlUtils = ErrorCatcher.ControlUtils
local SessionUtils = ErrorCatcher.SessionUtils
local SessionActions = ErrorCatcher.SessionActions

local STEP_NAME = ErrorCatcher.name .. "_ControlStep"
local AGAIN_NAME = ErrorCatcher.name .. "_Controls"
-- Game calls made per frame: one per control and one per child fetched, so a count costs a frame next to
-- nothing and takes a hundred frames or so. A control with more children than this is read in one frame.
local STEP_CALLS = 1000
local AGAIN_MS = 300000
-- A later count is a line when this many more controls were built than the last line said.
local GROWTH_LINE = 1000
-- A window with fewer controls is counted with the rest, not kept by name.
local MIN_KEPT = 20
local MIN_NAMED = 100
local MIN_GROWTH = 50
local MAX_NAMED = 8

---@return table
local function Census()
    return ErrorCatcher.state.controls
end

---@param control any
---@return string
local function NameOf(control)
    local name = control:GetName()
    if type(name) == "string" and name ~= "" then
        return name
    end
    return "(unnamed)"
end

---End the count under way and let go of every control it held.
local function Stop()
    local census = Census()
    census.running = false
    EVENT_MANAGER:UnregisterForUpdate(STEP_NAME)
    census.stack, census.root = nil, nil
end

---The count reached its end: keep it, and write it when it is the first, was asked for, or grew enough.
local function Done()
    local census = Census()
    Stop()
    local total, age = census.total, SessionActions.Age()
    SessionActions.Controls(total)
    local written = census.written
    local grown = written and total - written.total or 0
    if not written or census.force or grown >= GROWTH_LINE then
        local parts = { string.format("controls: %d under %d top-level windows", total, census.topCount) }
        if written then
            parts[#parts + 1] = string.format(" (%s%d in %s)", grown >= 0 and "+" or "", grown, SessionUtils.Span(age - written.age))
        else
            parts[#parts + 1] = string.format(", counted over %d frames", census.frames)
        end
        if written and not census.force then
            local grew = ControlUtils.Grew(census.counts, written.counts, MIN_GROWTH, MAX_NAMED)
            parts[#parts + 1] = "; grew most: " .. (#grew > 0 and table.concat(grew, ", ") or "no one window by much")
        else
            local largest = ControlUtils.Largest(census.counts, MAX_NAMED, MIN_NAMED)
            parts[#parts + 1] = "; largest: " .. (#largest > 0 and table.concat(largest, ", ") or "none of any size")
        end
        Log.Line("%s", table.concat(parts))
        census.written = { total = total, age = age, counts = census.counts }
    end
    census.counts = nil
end

---One frame of the count: a slice of controls, each counted to the top-level window it is under.
local function Step()
    local census = Census()
    census.frames = census.frames + 1
    local stack = census.stack
    local budget = STEP_CALLS
    while budget > 0 do
        local size = #stack
        if size > 0 then
            local control = stack[size]
            stack[size] = nil
            census.total = census.total + 1
            census.windowCount = census.windowCount + 1
            local children = control:GetNumChildren()
            budget = budget - 1 - children
            for index = 1, children do
                local child = control:GetChild(index)
                if child then
                    stack[#stack + 1] = child
                end
            end
        else
            -- The window under way is counted through: keep it by name when it is of any size.
            if census.window and census.windowCount >= MIN_KEPT then
                census.counts[census.window] = (census.counts[census.window] or 0) + census.windowCount
            end
            census.window = nil
            if census.next > census.topCount then
                Done()
                return
            end
            local top = census.root:GetChild(census.next)
            census.next = census.next + 1
            if top then
                census.window, census.windowCount = NameOf(top), 0
                stack[1] = top
            end
        end
    end
end

---Begin a count; its result is a line when it is the first, was asked for, or grew enough.
---@param force boolean|nil Asked for by hand: written whatever it says
---@return boolean started false when one is running or the game gives no root
function ControlActions.Begin(force)
    local census = Census()
    if census.running then
        return false
    end
    local root = rawget(_G, "GuiRoot")
    if type(root) ~= "userdata" and type(root) ~= "table" then
        Log.Once("controls:none", "controls: the game gives no GuiRoot here; nothing is counted")
        return false
    end
    local ok, topCount = pcall(root.GetNumChildren, root)
    if not ok or type(topCount) ~= "number" then
        Log.Once("controls:stopped", "controls: the count stopped: %s", tostring(topCount))
        return false
    end
    census.running, census.force = true, force == true
    census.root, census.topCount, census.next = root, topCount, 1
    census.stack, census.counts = {}, {}
    census.window, census.windowCount = nil, 0
    census.total, census.frames = 0, 0
    EVENT_MANAGER:RegisterForUpdate(STEP_NAME, 0, function()
        local stepped, err = pcall(Step)
        if not stepped then
            -- A count the game refuses is given up: an update left running would fail every frame.
            Stop()
            Census().counts = nil
            Log.Once("controls:stopped", "controls: the count stopped: %s", tostring(err))
        end
    end)
    return true
end

---Some time after the world is entered: the first count, and one every few minutes from then.
function ControlActions.Start()
    ControlActions.Begin(false)
    EVENT_MANAGER:RegisterForUpdate(AGAIN_NAME, AGAIN_MS, GameUtils.Guard("Controls.Again", function()
        ControlActions.Begin(false)
    end))
end

ErrorCatcher.ControlActions = ControlActions
