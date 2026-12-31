-- LibConsoleLoggerMemorySteps.lua: which step of play moves the add-on memory pool (off by default)
--
-- The game gives one pool figure for all add-ons together, so no log can name the add-on that takes the memory. This
-- one names the step of play that takes it: the pool and the Lua heap are read four times a second, and each change
-- is added to the step it fell in. Read beside the list of enabled add-ons that every UI load writes
-- (LibConsoleLoggerAddOns.lua), two UI loads with different add-ons switched on compare step by step.
--
--   MemorySteps.Get() -> boolean   the setting (saved)
--   MemorySteps.Set(on)            saves it, and starts or stops at once
--   MemorySteps.Apply()            starts or stops as saved and as logging is enabled (Main.lua, and the enable switch)
--   MemorySteps.WriteTotal()       the "mem total" line now, where it runs (before an export, Actions.lua)
--
-- THE STEPS. The HUD, in three parts: just after a backpack slot changed (loot, an item used), moving, still. The UI
-- load. Each later loading screen. The Inventory. A crafting station. Every other screen, under its own scene name.
-- A step holds the account from the reading before it was first seen. When it gives way to the HUD it holds it a little longer
-- (SETTLE_MS), since a screen's memory still moves as it closes and add-ons work on after an arrival; any other step
-- that starts meanwhile takes over at once. So every change lands in one step and the steps add up to the whole.
--
-- THE LINES, under the scope "MemorySteps":
--   mem step:   at the end of each Inventory visit and of each arrival: that step, then every step since the line before
--   mem total:  at each departure (a loading screen, a reload, a logout) and before an export: every step of this UI load
-- "made" is the sum of the heap's rises between readings: garbage as it is made, the game's own included, and a lower
-- bound (what is made and freed between two readings is not seen). Reading a step where the pool rises:
--   heap up as well, and the lowest heap higher line after line    live data that stays
--   heap level, much made                                          garbage: holes left in the pool
--   heap level, little made                                        the game's own memory, charged to add-ons
--
-- It must not change what it measures. The scene, the map and the player's motion are read, not listened for, so no
-- list that other add-ons share gets an entry; a map drawn again without changing is therefore not counted. A reading
-- makes no table and no string; text is made when a line is written. Switched off, nothing is registered and nothing
-- is kept.

LibConsoleLogger = LibConsoleLogger or {}

local MemorySteps = {}
LibConsoleLogger.MemorySteps = MemorySteps

local NAMESPACE = "LibConsoleLogger_MemorySteps"
local SCOPE = "MemorySteps"
local SAMPLE_MS = 250
local SETTLE_MS = 2000          -- a screen's account runs on this long into the HUD
local ARRIVAL_SETTLE_MS = 10000 -- an arrival's: add-ons were seen at work 6 s into one (console, 2026-11-24)
local SLOT_MS = 2000            -- the HUD counts as "after a slot change" this long
local MAX_STEPS = 22            -- screens past this many steps share one, which keeps a line under the saved-string limit

local HUD_SCENES = { hud = true, hudui = true, empty = true } -- "empty" is the scene manager's scene with nothing up
local SCENE_LABELS = { gamepad_inventory_root = "Inventory", gamepad_worldMap = "world map" }
local HUD_SLOT, HUD_MOVING, HUD_STILL = "HUD after a slot change", "HUD moving", "HUD still"
local UI_LOAD, LOADING, INVENTORY, STATION = "UI load", "loading screen", "Inventory", "crafting station"
local OTHER = "other screens"

---@class LibConsoleLoggerMemorySums
---@field pool number MB, the pool's change
---@field heap number MB, the heap's change
---@field made number MB, the heap's rises
---@field ms number
---@field times number how often the step began

---@class LibConsoleLoggerMemoryStep
---@field name string
---@field since LibConsoleLoggerMemorySums since the last "mem step" line
---@field total LibConsoleLoggerMemorySums since the start

-- Everything kept while it runs; nil while it does not.
---@type table|nil
local run = nil
local broken = false -- it threw in this UI load: it stays off

local function NewSums()
    return { pool = 0, heap = 0, made = 0, ms = 0, times = 0 }
end

---The step of that name, made the first time it is asked for.
---@param name string
---@return LibConsoleLoggerMemoryStep
local function Step(name)
    local step = run.byName[name]
    if step then
        return step
    end
    if #run.steps >= MAX_STEPS and name ~= OTHER then
        return Step(OTHER)
    end
    step = { name = name, since = NewSums(), total = NewSums() }
    run.byName[name] = step
    run.steps[#run.steps + 1] = step
    return step
end

-- ============================================================================
-- Reading
-- ============================================================================

---@param sums LibConsoleLoggerMemorySums
local function Add(sums, pool, heap, ms)
    sums.pool = sums.pool + pool
    sums.heap = sums.heap + heap
    sums.made = sums.made + (heap > 0 and heap or 0)
    sums.ms = sums.ms + ms
end

---Reads the figures, and adds their change since the last reading to the step that held the account.
local function Read()
    local now = GetGameTimeMilliseconds()
    local pool, heap = GetTotalUserAddOnMemoryPoolUsageMB(), collectgarbage("count") / 1024
    local step = run.step
    if not step then
        step = now < run.slotUntil and run.hudSlot or IsPlayerMoving() and run.hudMoving or run.hudStill
    end
    Add(step.since, pool - run.pool, heap - run.heap, now - run.now)
    Add(step.total, pool - run.pool, heap - run.heap, now - run.now)
    run.now, run.pool, run.heap = now, pool, heap
    run.highestPool = math.max(run.highestPool, pool)
    run.lowestHeap = math.min(run.lowestHeap, heap)

    local map = GetCurrentMapId()
    if map ~= run.map then
        run.map = map
        run.mapChanges = run.mapChanges + 1
    end
end

---The name of the step play is in now; nil on the HUD.
---@return string|nil
local function CurrentName()
    if run.loading then
        return run.arrivals == 0 and UI_LOAD or LOADING
    end
    local scene = SCENE_MANAGER:GetCurrentScene()
    local name = scene and scene:GetName()
    local onHud = name == nil or HUD_SCENES[name] == true
    if run.atStation then
        return STATION
    end
    if run.oldScene ~= scene then
        run.oldScene = nil
    elseif run.oldScene and not onHud then
        return run.oldName
    end
    if onHud then
        return nil
    end
    return SCENE_LABELS[name] or name
end

-- ============================================================================
-- Writing
-- ============================================================================

---A change in MB, signed, one decimal; never "-0.0".
local function Change(mb)
    if mb > -0.05 and mb < 0.05 then
        mb = 0
    end
    return string.format("%+.1f", mb)
end

-- For table.sort, by the figures it lists: the step the pool rose most in comes first.
local ORDER = {
    since = function(a, b)
        if a.since.pool ~= b.since.pool then return a.since.pool > b.since.pool end
        return a.name < b.name
    end,
    total = function(a, b)
        if a.total.pool ~= b.total.pool then return a.total.pool > b.total.pool end
        return a.name < b.name
    end,
}

---Every step that held the account, with its figures.
---@param which "since"|"total"
---@param except LibConsoleLoggerMemoryStep|nil
---@return string
local function StepsText(which, except)
    table.sort(run.steps, ORDER[which])
    local parts = {}
    for i = 1, #run.steps do
        local step = run.steps[i]
        local sums = step[which]
        if step ~= except and (sums.ms > 0 or sums.pool ~= 0) then
            parts[#parts + 1] = string.format("%s %s (heap %s, made %.1f) in %.0f s%s", step.name, Change(sums.pool),
                Change(sums.heap), sums.made, sums.ms / 1000, sums.times > 0 and string.format(" x%d", sums.times) or "")
        end
    end
    return #parts > 0 and table.concat(parts, ", ") or "nothing"
end

---@param line string
local function Write(line)
    LibConsoleLogger:For(SCOPE):Buffer(line)
end

---The step that just ended, and every step since the line before.
---@param step LibConsoleLoggerMemoryStep
---@param label string "Inventory visit 4"
local function WriteStep(step, label)
    local up = run.leftAt or run.now
    Write(string.format(
        "mem step: %s, %.0f s and %.0f s after: pool %.1f -> %.1f (%s), heap %.1f -> %.1f (%s, made %.1f); before it, since the last line: %s; since the last line in all: map changes %d, slot changes %d, saves %d, lowest heap %.1f",
        label, (up - run.beganAt) / 1000, (run.now - up) / 1000, run.beganPool, run.pool, Change(run.pool - run.beganPool),
        run.beganHeap, run.heap, Change(run.heap - run.beganHeap), step.since.made, StepsText("since", step),
        run.mapChanges, run.slotChanges, run.saves, run.lowestHeap))
    for i = 1, #run.steps do
        local since = run.steps[i].since
        since.pool, since.heap, since.made, since.ms, since.times = 0, 0, 0, 0, 0
    end
    run.mapChanges, run.slotChanges, run.saves, run.lowestHeap = 0, 0, 0, run.heap
end

local function WriteTotals()
    Read()
    Write(string.format("mem total: %.0f s, pool %.1f -> %.1f (%s, highest %.1f), heap %.1f -> %.1f (%s): %s",
        (run.now - run.startedAt) / 1000, run.startPool, run.pool, Change(run.pool - run.startPool), run.highestPool,
        run.startHeap, run.heap, Change(run.heap - run.startHeap), StepsText("total")))
end

-- ============================================================================
-- The steps in turn
-- ============================================================================

---@param step LibConsoleLoggerMemoryStep
local function Begin(step)
    run.step, run.leftAt = step, nil
    run.beganAt, run.beganPool, run.beganHeap = run.now, run.pool, run.heap
    step.since.times = step.since.times + 1
    step.total.times = step.total.times + 1
end

---Closes the account of the step that holds it, if one does: the HUD holds it next.
local function End()
    local step = run.step
    if not step then
        return
    end
    if step.name == INVENTORY then
        WriteStep(step, string.format("Inventory visit %d", step.total.times))
    elseif step.name == UI_LOAD or step.name == LOADING then
        WriteStep(step, string.format("arrival %d, %s", run.arrivals, step.name))
    end
    run.step, run.leftAt = nil, nil
end

---Hands the account on where play has moved on, as of the last reading.
local function Turn()
    local name = CurrentName()
    if name == nil then
        run.leftAt = run.step and (run.leftAt or run.now)
        return
    end
    local step = Step(name)
    if step == run.step then
        run.leftAt = nil -- (back within the settling time, as when an add-on hides the Inventory and shows it again)
        return
    end
    End()
    Begin(step)
end

---Whether the step that gave way to the HUD has held the account long enough since.
local function IsSettled()
    local name = run.step.name
    return run.now - run.leftAt >= ((name == UI_LOAD or name == LOADING) and ARRIVAL_SETTLE_MS or SETTLE_MS)
end

---The quarter second since the last reading goes to the step it ends in: a screen builds its lists as it opens.
local function Sample()
    Turn()
    Read()
    if run.leftAt and IsSettled() then
        End()
    end
end

local function Depart()
    Read()
    End()
    WriteTotals()
    run.loading, run.atStation = true, false
    Turn()
end

---An event says the step is over while its scene is still closing (the station's own, or the one from before a
---loading screen): until that scene is gone it is the ended step's. A scene that is not closing is the next step.
---@param name string
local function KeepScene(name)
    local scene = SCENE_MANAGER:GetCurrentScene()
    run.oldScene, run.oldName = scene and not scene:IsShowing() and scene or nil, name
end

local function Arrive()
    Read()
    if not run.loading then -- an arrival that no departure announced
        End()
        Begin(Step(LOADING))
    end
    run.loading, run.atStation = false, false
    run.arrivals = run.arrivals + 1
    KeepScene(run.step.name)
end

local function EnterStation()
    Read()
    run.atStation = true
    Turn()
end

local function LeaveStation()
    run.atStation = false
    KeepScene(STATION)
end

local function CountSlotChange()
    run.slotChanges = run.slotChanges + 1
    run.slotUntil = GetGameTimeMilliseconds() + SLOT_MS
end

local function CountSave()
    run.saves = run.saves + 1
end

-- ============================================================================
-- Starting and stopping
-- ============================================================================

local function Unregister()
    EVENT_MANAGER:UnregisterForUpdate(NAMESPACE)
    for event in pairs(run.handlers) do
        EVENT_MANAGER:UnregisterForEvent(NAMESPACE, event)
    end
    run = nil
end

---Runs one entry from the game. A throw ends the reading for this UI load, and one line in the buffer says why.
---@param fn function
local function Guarded(fn)
    local ok, err = pcall(fn)
    if not ok then
        broken = true
        Unregister()
        Write("the memory step log is switched off until the next UI load: " .. tostring(err))
    end
end

local function OnUpdate()
    Guarded(Sample)
end

local function OnEvent(event)
    Guarded(run.handlers[event])
end

---@param uiLoading boolean|nil the UI is loading: the game may already say the player is active then
local function Start(uiLoading)
    local active = not uiLoading and IsPlayerActivated()
    local now = GetGameTimeMilliseconds()
    local pool, heap = GetTotalUserAddOnMemoryPoolUsageMB(), collectgarbage("count") / 1024
    run = {
        steps = {}, byName = {},
        step = nil,          -- the step holding the account; nil is the HUD
        leftAt = nil,        -- when that step gave way to the HUD, while its account still runs
        beganAt = now, beganPool = pool, beganHeap = heap,
        loading = not active,
        atStation = false,
        oldScene = nil, oldName = nil, -- the scene still up as an event ended a step, and that step (KeepScene)
        arrivals = active and 1 or 0, -- switched on in play, this UI load has had its first
        slotUntil = 0,
        now = now, pool = pool, heap = heap, map = GetCurrentMapId(),
        startedAt = now, startPool = pool, startHeap = heap, highestPool = pool,
        mapChanges = 0, slotChanges = 0, saves = 0, lowestHeap = heap, -- since the last "mem step" line
        handlers = {
            [EVENT_PLAYER_DEACTIVATED] = Depart,
            [EVENT_PLAYER_ACTIVATED] = Arrive,
            [EVENT_CRAFTING_STATION_INTERACT] = EnterStation,
            [EVENT_END_CRAFTING_STATION_INTERACT] = LeaveStation,
            [EVENT_INVENTORY_SINGLE_SLOT_UPDATE] = CountSlotChange,
            [EVENT_SAVE_DATA_START] = CountSave,
        },
    }
    run.hudSlot, run.hudMoving, run.hudStill = Step(HUD_SLOT), Step(HUD_MOVING), Step(HUD_STILL)
    Step(UI_LOAD); Step(LOADING); Step(INVENTORY); Step(STATION) -- (made first, so that MAX_STEPS never takes them)
    Turn()
    for event in pairs(run.handlers) do
        EVENT_MANAGER:RegisterForEvent(NAMESPACE, event, OnEvent)
    end
    EVENT_MANAGER:AddFilterForEvent(NAMESPACE, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    EVENT_MANAGER:RegisterForUpdate(NAMESPACE, SAMPLE_MS, OnUpdate)
end

---@return boolean
function MemorySteps.Get()
    return LibConsoleLogger:_EnsureSavedVars() and LibConsoleLogger.savedVars.memorySteps == true
end

---@param on boolean
function MemorySteps.Set(on)
    if LibConsoleLogger:_EnsureSavedVars() then
        LibConsoleLogger.savedVars.memorySteps = on == true
    end
    MemorySteps.Apply()
end

---@param uiLoading boolean|nil from the library's own load event
function MemorySteps.Apply(uiLoading)
    if not LibConsoleLogger.loaded then
        return
    end
    local wanted = MemorySteps.Get() and LibConsoleLogger:IsEnabled() and not broken
    if wanted and not run then
        Start(uiLoading)
    elseif run and not wanted then
        MemorySteps.WriteTotal()
        if run then
            Unregister()
        end
    end
end

function MemorySteps.WriteTotal()
    if run then
        Guarded(WriteTotals)
    end
end
