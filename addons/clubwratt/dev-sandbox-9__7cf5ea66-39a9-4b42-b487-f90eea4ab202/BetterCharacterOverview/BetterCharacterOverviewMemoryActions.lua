-- BetterCharacterOverviewMemoryActions.lua: memory figures, the full collection, and the watch that runs while All Inventories is open.
-- See ARCHITECTURE.md.
local BCO = BetterCharacterOverview
local I = BCO.internal
-- @imports begin
local DebugLogger = I.DebugLogger
local GameMs = I.GameMs
local HeapMB = I.HeapMB
local MemoryFigure = I.MemoryFigure
local MemoryLog = I.MemoryLog
local PoolMB = I.PoolMB
-- @imports end

-- ---------------------------------------------------------------------
-- Memory while All Inventories is open
-- ---------------------------------------------------------------------
-- The console's collector does not keep up with what a screen leaves
-- behind, so this add-on asks for collections itself.
--
-- Seen on console (1.18.0, 2026-11-30): a call that did its work took 58
-- to 68 ms and freed 22.7, 5.1 and 4.6 MB of Lua heap; the first call of
-- the UI load returned in 1 ms and freed 0.4 MB. So a call that frees
-- under COLLECT_AGAIN_BELOW_MB is taken for one that only finished a
-- collection already under way, and is made once more (the game's own
-- debug code collects twice in a row).
local COLLECT_AGAIN_BELOW_MB = 1

---@param heapBefore number|nil the Lua heap in MB just before the call
---@return boolean collected the game took the call
---@return boolean again it was made twice
---@return number|nil heapAfter
local function CollectNow(heapBefore)
    local collected = pcall(collectgarbage, "collect")
    local heapAfter = HeapMB()
    local again = collected
        and heapBefore ~= nil
        and heapAfter ~= nil
        and heapBefore - heapAfter < COLLECT_AGAIN_BELOW_MB

    if again then
        pcall(collectgarbage, "collect")
        heapAfter = HeapMB()
    end

    return collected, again, heapAfter
end

local function CollectedText(collected, again)
    return collected and (again and "ran twice" or "ran")
        or "refused by the game"
end

-- What ran since the last memory line, so that a line which shows memory
-- growing also says what was busy. Counted always (one table write each).
local VISIT_COUNT_NAMES = {
    "index builds",
    "source updates",
    "character scans",
    "category list refreshes",
    "item list refreshes",
    "search callbacks",
    "search refreshes",
    "selection changes",
    "tooltips scheduled",
    "item tooltips",
    "category tooltips",
    "header refreshes",
}
local visitCounts = {}

local function Count(name)
    visitCounts[name] = (visitCounts[name] or 0) + 1
end

-- The counts as text, largest first in the order above, and reset.
local function TakeCounts()
    local parts = {}

    for index = 1, #VISIT_COUNT_NAMES do
        local name = VISIT_COUNT_NAMES[index]
        local value = visitCounts[name]

        if value then
            parts[#parts + 1] = name .. " " .. value
        end
    end

    visitCounts = {}

    return #parts > 0 and table.concat(parts, ", ") or "nothing"
end

-- Seen on console (1.18.0, 2026-11-30): with All Inventories open the
-- add-on pool went from 71.9 to 85.9 of 100 MB in under a minute, 2 MB
-- every 5 to 10 s, and the UI was reloaded by the game within the next
-- 106 s (the pool's limit, by the rate). The collection after the close
-- comes too late for that, so the heap is read once a second while All
-- Inventories is open and a collection runs whenever it stands
-- VISIT_GARBAGE_LIMIT_MB over its low-water mark. A heap that does not
-- fall is held, not garbage: the mark moves up and the next collection
-- waits for the next 4 MB.
local VISIT_WATCH_NAME = "BetterCharacterOverview_VisitWatch"
local VISIT_WATCH_MS = 1000
local VISIT_GARBAGE_LIMIT_MB = 4
-- /bcolog: a line whenever the pool stands this far over the last line.
local VISIT_GROWTH_LINE_MB = 2
local VISIT_MAX_LINES = 30

---@type { startedMs: number, lowHeap: number|nil, linePool: number|nil, lineHeap: number|nil, lines: integer, collections: integer }|nil
local visit = nil

-- One memory line of the visit, with what ran since the line before.
local function VisitLine(fmt, ...)
    if not visit or not DebugLogger() then
        return
    end

    if visit.lines >= VISIT_MAX_LINES then
        return
    end

    visit.lines = visit.lines + 1

    local okText, text = pcall(string.format, fmt, ...)

    MemoryLog(
        "%s; since the line before: %s",
        okText and text or tostring(fmt),
        TakeCounts()
    )

    visit.linePool, visit.lineHeap = PoolMB(), HeapMB()
end

function BCO:VisitWatchTick()
    if not visit then
        return
    end

    local heap = HeapMB()

    if not heap then
        return
    end

    if not visit.lowHeap or heap < visit.lowHeap then
        visit.lowHeap = heap
    end

    local openSeconds = math.floor((GameMs() - visit.startedMs) / 1000)

    if heap - visit.lowHeap >= VISIT_GARBAGE_LIMIT_MB then
        local poolBefore = PoolMB()
        local startedMs = GameMs()
        local collected, again, heapAfter = CollectNow(heap)

        visit.collections = visit.collections + 1
        visit.lowHeap = heapAfter or heap

        VisitLine(
            "open %d s, collection #%d (%s, %d ms): add-on pool %s -> %s MB, Lua heap %s -> %s MB",
            openSeconds,
            visit.collections,
            CollectedText(collected, again),
            GameMs() - startedMs,
            MemoryFigure(poolBefore),
            MemoryFigure(PoolMB()),
            MemoryFigure(heap),
            MemoryFigure(heapAfter)
        )
        return
    end

    local pool = PoolMB()

    if pool
        and visit.linePool
        and pool - visit.linePool >= VISIT_GROWTH_LINE_MB
    then
        VisitLine(
            "open %d s, no collection due: add-on pool %s -> %s MB, Lua heap %s -> %s MB",
            openSeconds,
            MemoryFigure(visit.linePool),
            MemoryFigure(pool),
            MemoryFigure(visit.lineHeap),
            MemoryFigure(heap)
        )
    end
end

-- All Inventories has become the current tab.
function BCO:StartVisitWatch()
    if visit then
        return
    end

    local heap = HeapMB()

    visit = {
        startedMs = GameMs(),
        lowHeap = heap,
        linePool = PoolMB(),
        lineHeap = heap,
        lines = 0,
        collections = 0,
    }
    visitCounts = {}

    EVENT_MANAGER:RegisterForUpdate(
        VISIT_WATCH_NAME,
        VISIT_WATCH_MS,
        function()
            BCO:VisitWatchTick()
        end
    )
end

-- All Inventories is no longer the current tab (another tab, or Inventory
-- closed).
function BCO:StopVisitWatch()
    if not visit then
        return
    end

    EVENT_MANAGER:UnregisterForUpdate(VISIT_WATCH_NAME)

    -- The line of the visit that is always written, whatever the cap.
    visit.lines = 0

    VisitLine(
        "All Inventories left after %d s and %d collections while open: add-on pool %s MB, Lua heap %s MB",
        math.floor((GameMs() - visit.startedMs) / 1000),
        visit.collections,
        MemoryFigure(PoolMB()),
        MemoryFigure(HeapMB())
    )

    visit = nil
end

-- @exports
-- What later files use of this one (see BetterCharacterOverview.lua, BCO.internal).
I.CollectNow = CollectNow
I.CollectedText = CollectedText
I.Count = Count
