-- DevSandbox3SaveMeasureActions.lua: one line a save the game begins: how long the frames around it were, and how much
-- of each was add-on code. Registered only while MEASURE SAVES is on (it is off at every UI load).
--
--   save 4: 5 MB of text in long strings held (...) | longest frame 148 ms (add-ons 1 ms), begun 150 ms before the
--   save's start | of 50 ms or more: 1, 148 ms in all | usual frame 17 ms | frames of 25 ms or more, from the save's start: -150: 148 (1), +20: 33 (0) | ...
--
-- A frame's length is the time between two frame starts (GetFrameTimeMilliseconds), read at the next frame together
-- with the add-on time the game counted for it (GetTotalUserAddOnCPUTimeUsedLastFrameMS). The long frame stands BEFORE
-- the game's save start event (All Inventories' `close:` lines, 2026-12-30: begun at 216 ms, 127 ms long, the event at
-- 346), so the frames are kept as they pass, in a ring, and read once the save is over.
local Measure = {}
local Probe = DevSandbox3.SaveProbe

local NAME = "DevSandbox3SaveProbe_Measure"

Measure.BEFORE_MS = 600     -- the frames looked at: from this long before the save (or the game's ask for one)
Measure.AFTER_MS = 400      -- to this long after its end: about 0.9 s after the start, where the game often has a second
                            -- long frame (131 of the 242 closings in the console's log to 2026-12-30)
Measure.WAIT_MS = 2000      -- how long an ask waits for its save before the line is written without one
Measure.SAVE_MS = 3500      -- and a save for its end (93 of 243 ended more than 2 s after their start)
Measure.ASK_MS = 1500       -- a save beginning later than this after an ask is not that ask's
Measure.TOGETHER_MS = 400   -- asks this close, no save begun yet, are one closing
Measure.LISTED_MS = 25      -- a frame of this length is listed
Measure.LISTED_MOST = 12
Measure.LONG_MS = 50        -- a frame a player sees as a hitch; these are summed
local RING = 512            -- frames kept: over 4 s at 120 a second, 8 s at 60

local on = false
local starts, lengths, addOns, passed = {}, {}, {}, 0
local lastFrame = nil
local scene, sceneBefore, sceneLeftAt = "none", "none", 0
local saves = 0
local watch = nil           -- the save, or the ask, whose line is still to be written
local sorted = {}
local diskIndex = nil       -- this add-on's place in the game's add-on list

function Measure.IsOn() return on end

local function DiskText()
    if not diskIndex then return "not read" end
    return string.format("%.2f MB", GetAddOnManager():GetUserAddOnSavedVariablesDiskUsageMB(diskIndex) or 0)
end

---When something happened, against the moment the line counts from.
local function Side(ms) return ms < 0 and string.format("%d ms before", -ms) or string.format("%d ms after", ms) end

local function Write(w)
    local from = w.start or w.at
    local first, last = w.at - Measure.BEFORE_MS, w.finished
    local longest, longestAddOns, longestAt, count, listed, more, long, longMs = 0, 0, 0, 0, {}, 0, 0, 0
    for i = math.max(1, passed - RING + 1), passed do
        local slot = (i - 1) % RING + 1
        local start, length = starts[slot], lengths[slot]
        if start + length > first and start < last then
            count = count + 1
            sorted[count] = length
            if length > longest then longest, longestAddOns, longestAt = length, addOns[slot], start - from end
            if length >= Measure.LONG_MS then long, longMs = long + 1, longMs + length end
            if length >= Measure.LISTED_MS then
                if #listed < Measure.LISTED_MOST then
                    listed[#listed + 1] = string.format("%+d: %d (%d)", start - from, length, addOns[slot])
                else
                    more = more + 1
                end
            end
        end
    end
    for i = #sorted, count + 1, -1 do sorted[i] = nil end
    table.sort(sorted)
    local mark = w.start and "the save's start" or "the ask"
    local head
    if w.start then
        saves = saves + 1
        head = string.format("save %d", saves)
    else
        head = string.format("NO SAVE in the %.1f s after ask %d", (w.finished - w.at) / 1000, w.ask)
    end
    local ask = "no ask watched"
    if w.ask then
        ask = string.format("ask %d %s%s%s", w.ask, w.through and "let through" or "held back",
            w.asks > 1 and string.format(" (%d asks in this closing, the others held back)", w.asks) or "",
            w.start and string.format(", %d ms before the save's start", w.start - w.at) or "")
    end
    Probe.Log("%s: %s | longest frame %d ms (add-ons %d ms), begun %s %s | of 50 ms or more: %d, %d ms in all | usual frame %d ms | frames of %d ms or more, from %s: %s%s | %s | %s | scene %s (%s), %s left %d ms before | pool %s, this add-on's saved data on disk %s%s",
        head, w.heldText, longest, longestAddOns, Side(longestAt), mark, long, longMs, sorted[math.ceil(count / 2)] or 0, Measure.LISTED_MS, mark,
        #listed > 0 and table.concat(listed, ", ") or "none", more > 0 and string.format(", %d more", more) or "",
        w.start and (w.ended and string.format("the save ended %d ms after its start", w.ended - w.start) or "the save's end not seen") or "nothing begun",
        ask, w.scene, w.sceneState, w.sceneBefore, w.at - w.sceneLeftAt, w.pool, DiskText(),
        w.cut and " | cut short by the next" or "")
end

---The line is written with the watch already off, so a throw here is not thrown again at every frame.
local function Finish(cut)
    local w = watch
    watch = nil
    w.cut, w.finished = cut, GetGameTimeMilliseconds()
    Write(w)
end

---Note which scene is up, and which it took over from. @return any the scene
local function NoteScene()
    local current = SCENE_MANAGER:GetCurrentScene()
    local name = current and current:GetName() or "none"
    if name ~= scene then scene, sceneBefore, sceneLeftAt = name, scene, GetFrameTimeMilliseconds() end
    return current
end

local function Open(now)
    local current = NoteScene()
    watch = {
        at = now, asks = 0, heldText = Probe.HeldText(), pool = Probe.PoolText(),
        scene = scene, sceneState = current and tostring(current:GetState()) or "none", sceneBefore = sceneBefore, sceneLeftAt = sceneLeftAt,
    }
end

---When a watch's line is written.
local function Due(w)
    if not w.start then return w.at + Measure.WAIT_MS end
    return math.min(w.start + Measure.SAVE_MS, w.ended and w.ended + Measure.AFTER_MS or math.huge)
end

local function Tick()
    local now = GetFrameTimeMilliseconds()
    if lastFrame and now > lastFrame then
        passed = passed + 1
        local slot = (passed - 1) % RING + 1
        starts[slot], lengths[slot], addOns[slot] = lastFrame, now - lastFrame, GetTotalUserAddOnCPUTimeUsedLastFrameMS()
    end
    lastFrame = now
    NoteScene()
    if watch and now >= Due(watch) then Finish() end
end

---The game asked for a save and the thinning test saw it (SaveThin calls this before the game's own call runs).
---@param ask integer
---@param through boolean let through
function Measure.Asked(ask, through)
    if not on then return end
    local now = GetGameTimeMilliseconds()
    -- the same closing's second ask, its save under way (the Inventory asks as it hides from an item list and again once
    -- hidden): held back, it is that save's; a line of its own would lay the save's frame at its door
    local second = watch and watch.ask and not through and not watch.ended and now - watch.at <= Measure.ASK_MS
    if watch and not second and (watch.start or now - watch.at > Measure.TOGETHER_MS) then Finish(true) end
    if not watch then Open(now) end
    watch.asks, watch.ask, watch.through = watch.asks + 1, watch.through and watch.ask or ask, watch.through or through
end

local function Began()
    local now = GetGameTimeMilliseconds()
    if watch and (watch.start or now - watch.at > Measure.ASK_MS) then Finish(true) end
    if not watch then Open(now) end
    watch.start = now
end

local function Ended()
    if watch and watch.start and not watch.ended then watch.ended = GetGameTimeMilliseconds() end
end

function Measure.Start()
    if on then return end
    on = true
    passed, lastFrame, watch = 0, nil, nil
    NoteScene()
    local manager = GetAddOnManager()
    for i = 1, manager:GetNumAddOns() do
        if (manager:GetAddOnInfo(i)) == DevSandbox3.name then diskIndex = i end
    end
    EVENT_MANAGER:RegisterForUpdate(NAME, 0, Tick)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SAVE_DATA_START, Began)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_SAVE_DATA_COMPLETE, Ended)
    Probe.Log("measuring on, dev sandbox 3 v%s: %s; pool %s, the add-ons' saved data on disk %.2f MB in all, this one's %s", DevSandbox3.version,
        Probe.HeldText(), Probe.PoolText(), manager:GetTotalUserAddOnSavedVariablesDiskUsageMB(), DiskText())
end

function Measure.Stop()
    if not on then return end
    if watch then Finish(true) end
    on = false
    EVENT_MANAGER:UnregisterForUpdate(NAME)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_SAVE_DATA_START)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_SAVE_DATA_COMPLETE)
    Probe.Log("measuring off after %d saves", saves)
end

DevSandbox3.SaveMeasure = Measure
