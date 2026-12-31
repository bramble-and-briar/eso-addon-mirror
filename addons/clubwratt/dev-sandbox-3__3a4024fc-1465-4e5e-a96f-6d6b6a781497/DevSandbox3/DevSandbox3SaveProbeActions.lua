-- DevSandbox3SaveProbeActions.lua: the save cost probe's saved variable: fill it with one made-up shape, empty it, and
-- say in the log what it holds. SCAFFOLDING: the four DevSandbox3Save* files, their settings section and their saved
-- variable go once it is known what the game's write of the saved data costs (README, "Save cost probe").
--
-- Everything here ends with the UI load but the interval and the marker: a shape found at load is let go at once, so
-- that one forgotten is not carried into a login with every add-on on.
--
-- The saved variable, DevSandbox3SaveProbeSavedVars, is a table of its own beside the sandbox's:
--   shape      a list of lists or named tables (ShapeUtils), only while one is held
--   interval   seconds between two saves let through (SaveThin), once changed
--   marker     see SaveThin; markers: how many were ever set
local Probe = {}
local ShapeUtils = DevSandbox3.SaveShapeUtils

local SAVED_NAME = "DevSandbox3SaveProbeSavedVars"
local SCOPE = "SaveProbe"
local UPDATE = "DevSandbox3SaveProbe_Work"

Probe.WORK_MS = 5           -- a frame's share while a shape is made or let go; the settings page is up meanwhile
Probe.COLLECT_MS = 2        -- of it, the collector's
Probe.BATCHES_MOST = 60     -- a frame
Probe.POOL_LIMIT_MB = 55    -- nothing is begun that could pass this, nor carried on past it: the game warns at 70
Probe.COLLECT_FRAMES_MOST = 900

---@type table the raw saved table
Probe.saved = nil
Probe.held = nil            -- { shape, strings, bytes, tables, entries } of what is held
Probe.said = nil            -- the last refusal, shown on the status row
Probe.rows = {}             -- the settings rows whose words change by themselves

local work = nil            -- { shape or nil (empty only), job, cycles, frames, began }
local logger = nil

local function Logger()
    if not logger and LibConsoleLogger and LibConsoleLogger.For then logger = LibConsoleLogger:For(SCOPE) end
    return logger
end

function Probe.Log(fmt, ...)
    local to = Logger()
    if to then to:Buffer(select("#", ...) > 0 and string.format(fmt, ...) or fmt) end
end

---Whether a line logged now is kept anywhere.
function Probe.IsLogging()
    return LibConsoleLogger ~= nil and (not LibConsoleLogger.IsEnabled or LibConsoleLogger:IsEnabled()) and true or false
end

---12345 -> "12,345"
function Probe.Count(n)
    local text, found = string.format("%d", n), 1
    while found > 0 do text, found = string.gsub(text, "^(%-?%d+)(%d%d%d)", "%1,%2") end
    return text
end

function Probe.PoolText()
    return string.format("%.1f MB", GetTotalUserAddOnMemoryPoolUsageMB())
end

function Probe.HeldText()
    local held = Probe.held
    if work then return "a shape is being made or let go" end
    if not held then return "nothing held" end
    return string.format("%s held (%s strings of %.2f MB in all, %s tables, %s entries)", held.shape.label,
        Probe.Count(held.strings), held.bytes / 1048576, Probe.Count(held.tables), Probe.Count(held.entries))
end

---The status row's words.
function Probe.StatusText()
    if Probe.said then return Probe.said end
    if work then return work.shape and "WAIT: filling" or "WAIT: emptying" end
    return Probe.held and ("READY: holds " .. Probe.held.shape.label) or "READY: holds nothing"
end

---The words of a shape's own row.
function Probe.ShapeRowText(shape)
    local state = "FILL: "
    if work and work.shape == shape then state = "WAIT: " elseif Probe.held and Probe.held.shape == shape then state = "HELD: " end
    return state .. shape.label
end

---@param but table|nil the row being pressed: the library is still at work on it
function Probe.Refresh(but)
    for _, row in ipairs(Probe.rows) do
        if row ~= but and row.UpdateControl then row:UpdateControl() end
    end
end

local function End(reason)
    EVENT_MANAGER:UnregisterForUpdate(UPDATE)
    local done = work
    work = nil
    if reason then
        Probe.said = "STOPPED: " .. reason
        Probe.Log("shape: %s not held: %s; pool %s", done.shape and done.shape.label or "nothing", reason, Probe.PoolText())
    else
        Probe.Log("shape: %s; made in %s ms over %d frames; pool %.1f -> %s", Probe.HeldText(),
            Probe.Count(GetGameTimeMilliseconds() - done.began), done.frames, done.pool, Probe.PoolText())
    end
    Probe.Refresh()
end

---Step the collector for `ms`. @return boolean whether it came to the end of a cycle
local function Collect(ms)
    local untilMs, ended = GetGameTimeMilliseconds() + ms, false
    for _ = 1, Probe.BATCHES_MOST do
        if collectgarbage("step", 1000) then ended = true break end
        if GetGameTimeMilliseconds() >= untilMs then break end
    end
    return ended
end

---One frame's share. First the last shape goes, over two whole cycles of the collector (the first may have been under
---way already), so that two shapes never stand in the pool together; then the new one is made.
local function Work()
    work.frames = work.frames + 1
    if work.cycles < 2 and work.frames < Probe.COLLECT_FRAMES_MOST then
        if Collect(Probe.WORK_MS) then work.cycles = work.cycles + 1 end
        return
    end
    if not work.shape then return End() end
    local pool = GetTotalUserAddOnMemoryPoolUsageMB()
    if not work.job then
        if pool + work.shape.poolMB > Probe.POOL_LIMIT_MB then
            return End(string.format("the add-ons' memory stands at %.0f MB and this shape may take %d; switch other add-ons off", pool, work.shape.poolMB))
        end
        work.job = ShapeUtils.Begin(work.shape)
    end
    if pool > Probe.POOL_LIMIT_MB then
        return End(string.format("the add-ons' memory reached %.0f MB", pool))
    end
    local job, untilMs, done = work.job, GetGameTimeMilliseconds() + Probe.WORK_MS - Probe.COLLECT_MS, false
    for _ = 1, Probe.BATCHES_MOST do
        done = ShapeUtils.Step(job)
        if done or GetGameTimeMilliseconds() >= untilMs then break end
    end
    if done then
        Probe.saved.shape = job.root   -- whole or not at all: a save while it is made writes none of it
        Probe.held = { shape = job.shape, strings = job.strings, bytes = job.bytes, tables = job.tables, entries = job.entries }
        return End()
    end
    Collect(Probe.COLLECT_MS)
end

local function Begin(shape)
    if work then return end
    Probe.saved.shape, Probe.held, Probe.said = nil, nil, nil
    work = { shape = shape, cycles = 0, frames = 0, began = GetGameTimeMilliseconds(), pool = GetTotalUserAddOnMemoryPoolUsageMB() }
    EVENT_MANAGER:RegisterForUpdate(UPDATE, 0, function()
        local ok, err = pcall(Work)
        if not ok and work then End("a fault, " .. tostring(err)) end
    end)
    Probe.Refresh()
end

---@param shape DevSandbox3SaveShape
function Probe.Fill(shape) Begin(shape) end
function Probe.Clear() Begin(nil) end

---Send this probe's lines alone, whatever scope the library is set to, and leave its scope as it was.
function Probe.Export()
    if not Probe.IsLogging() then Probe.said = "STOPPED: LibConsoleLogger is missing or its logging is off" Probe.Refresh() return end
    local scope = LibConsoleLogger:GetScope()
    LibConsoleLogger:SetScope(SCOPE)
    local called, ok, reason = pcall(LibConsoleLogger.Export, LibConsoleLogger)
    LibConsoleLogger:SetScope(scope)
    if not (called and ok) then Probe.said = "STOPPED: the export did not start: " .. tostring(called and reason or ok) Probe.Refresh() end
end

---At this add-on's load event: take the saved table, let a shape left in it go, read the marker.
function Probe.Load()
    local saved = _G[SAVED_NAME]
    if type(saved) ~= "table" then
        saved = {}
        _G[SAVED_NAME] = saved
    end
    Probe.saved = saved
    if saved.shape then
        saved.shape = nil
        Probe.Log("shape: one was on disk at this UI load; let go, and off the disk with the next save")
    end
    DevSandbox3.SaveThin.ReadMarker()
end

DevSandbox3.SaveProbe = Probe
