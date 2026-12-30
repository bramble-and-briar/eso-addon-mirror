if not BattleScrollsEnvironment.enabled then return end

-- Personal playground module: splits the growth of the shared console Add-On
-- Memory gauge by the add-on whose callback was running when it grew.
--   /gaugesplit           what grew since login, during login, combat and idle apart
--   /gaugesplit <name>    start a phase of that name (e.g. "journal" before opening it);
--                         the next combat or /gaugesplit idle ends it
-- The report also travels in the debug block of a share (network/debugblock.lua).
--
-- Every manifest file loads before the first EVENT_ADD_ON_LOADED is dispatched, so
-- registrations made in any add-on's initializer pass through here, whatever the
-- load order. Callbacks registered while the files load do not.
--
-- The game stores the trust of the calling stack with each registered callback, so
-- the game's own registrations must never run through a function of ours: its
-- callbacks would lose access to private functions. SecurePostHook runs the original
-- under its own caller first. Only a registration with an add-on on its stack, which
-- is untrusted anyway, is then replaced by a measured one.
--
-- The game refuses a second registration under a name in use. If the first was made
-- while the files loaded, that is not noticed here and the second replaces it.
--
-- Not measured, and reported as "elsewhere": control and scene handlers, hooks, and
-- the engine itself. Work that runs through LibAsync gets a row for each job name, see
-- jobLabel. Allocations that reuse free space do not move the gauge. "lua" is what
-- the callbacks added to the Lua heap, garbage included: gauge growth with next to
-- no lua beside it is native memory.
--
-- A phase that starts after login or with the command, and ends with the command, also says what its growth is
-- made of, see takeCensus: Lua objects in use, free space in the segments Lua holds, and the rest, which is native.
-- The Lua heap includes the game's own UI, which is not on the gauge: growth there counts as in use, and lowers the
-- rest by as much.
--
-- The report counts the registrations it saw, those from add-ons and the measured calls, and prints a stack
-- without an add-on if none was ever found, so that an empty split can be told from a broken one.
--
-- Only a call stack says which add-on registers, and one is slow to print: up to 30 functions with 20 locals each,
-- tables among them field by field. The game stops the EVENT_ADD_ON_LOADED handlers of all add-ons after one second
-- together, so a stack is the last resort, see ownerOf.
local ACCOUNTS = { ["@Semigroup"] = true, ["@Semigroup1329"] = true }
if not ACCOUNTS[GetDisplayName()] then return end

local gauge = GetTotalUserAddOnMemoryPoolUsageMB
local heap = collectgarbage

local OWN_FILE = "gaugesplit.lua:"
local BYTES_PER_MIB = 1048576
local MAX_ROWS = 6
local MAX_STACK_LINES = 8
local UPDATE = "update"

---@class GaugeSplitRow
---@field calls number
---@field grew number MiB, net of what was returned
---@field lua number MiB added to the Lua heap

---@class GaugeSplitPhase
---@field name string
---@field total number MiB the gauge moved by while the phase was active
---@field rows table<string, GaugeSplitRow> By add-on folder
---@field made GaugeSplitCensus|nil Sum of the changes over the stretches with a census at both ends

---@class GaugeSplitCensus All in MiB
---@field gauge number After a full collection
---@field used number What the Lua objects in use take on the gauge
---@field free number Free space in the segments Lua holds

---@type GaugeSplitPhase[]
local phases = {}
---@type GaugeSplitPhase
local current
local phaseStart = 0
---@type GaugeSplitCensus|nil
local startCensus

-- Gauge per requested byte, measured on Xbox with objects of mixed sizes (docs/addon-memory-research.md)
local GAUGE_PER_LUA_BYTE = 1.08
-- A table with one array slot takes two chunks, of 72 and 32 bytes. A batch is smaller than a segment (4,096 bytes)
local FILLER_BYTES, FILLER_BATCH = 104, 16
local FILL_LIMIT_MS = 300

---Counts what is in use, then fills the free space with small tables until Lua needs a new segment. Costs two full
---collections and that segment, which the next allocations reuse.
---Has to run in a callback of this add-on: allocations of trusted code, which calls slash commands, are not on the gauge.
---@return GaugeSplitCensus|nil census nil where the Lua heap is not on the gauge (PC and Mac), so that it never moves
local function takeCensus()
    heap("collect")
    local before, used = gauge(), heap("count") / 1024 * GAUGE_PER_LUA_BYTE
    local deadline = GetGameTimeMilliseconds() + FILL_LIMIT_MS
    local chain, count, moved = nil, 0, false
    repeat
        for _ = 1, FILLER_BATCH do chain = { chain } end
        count = count + FILLER_BATCH
        moved = gauge() ~= before
    until moved or GetGameTimeMilliseconds() > deadline
    chain = nil
    heap("collect")
    return moved and { gauge = before, used = used, free = count * FILLER_BYTES / BYTES_PER_MIB } or nil
end

---@param name string
---@return GaugeSplitPhase
local function phaseOf(name)
    for _, phase in ipairs(phases) do
        if phase.name == name then return phase end
    end
    ---@type GaugeSplitPhase
    local phase = { name = name, total = 0, rows = {} }
    phases[#phases + 1] = phase
    return phase
end

---@param name string
---@param withCensus boolean|nil
local function enter(name, withCensus)
    if current then current.total = current.total + gauge() - phaseStart end
    local census = withCensus and takeCensus() or nil
    if census and startCensus then
        local made = current.made or { gauge = 0, used = 0, free = 0 }
        for field, value in pairs(census) do made[field] = made[field] + value - startCensus[field] end
        current.made = made
    end
    current, phaseStart, startCensus = phaseOf(name), gauge(), census
end

-----------------------------------------------------------
-- Whose callback is it
-----------------------------------------------------------

---The add-on folder in a traceback line: "user:/AddOns/<folder>/file.lua:1:" on PC,
---"percache:/AddOnsManaged/<id>/<folder>/file.lua:1:" on console
---@param line string
---@return string|nil
local function folderOf(line)
    return line:match("AddOns/([^/]+)/") or line:match("AddOnsManaged/[^/]+/([^/]+)/")
end

-- Registrations that reached the hooks, those an add-on was found for, printed stacks, and calls of measured
-- callbacks
local seenCount, ownedCount, stackCount, callCount = 0, 0, 0, 0
---@type string|nil
local stackWithoutAddOn

---The add-on nearest to the registration on the call stack, nil when there is none.
---Under each function the client also lists its locals between <Locals> and </Locals>, with
---functions printed as a path. Those say nothing about who called, and the game's own code can
---hold an add-on's function in a local. A local can hold a whole traceback too, hence the depth.
---@return string|nil
local function callerAddOn()
    stackCount = stackCount + 1
    local depth = 0
    local stack = debug.traceback("", 2)
    for line in stack:gmatch("[^\n]+") do
        local _, opened = line:gsub("<Locals>", "")
        local _, closed = line:gsub("</Locals>", "")
        if depth == 0 and opened == 0 and not line:find(OWN_FILE, 1, true) then
            local folder = folderOf(line)
            if folder then
                return line:find("inventory_poc", 1, true) and folder .. " inventory" or folder
            end
        end
        depth = depth + opened - closed
    end
    stackWithoutAddOn = stack
end

-- Owners found so far. Add-ons register one function under hundreds of names (an ability each), or many events
-- under one name
---@type table<string, string>
local ownerByName = {}
---@type table<function, string>
local ownerByCallback = setmetatable({}, { __mode = "k" })
---@type string|nil
local lastFound
-- Add-on whose measured callback is running. Stays behind when that callback raises an error
---@type string|nil
local running

---The add-on a registration belongs to, nil for the game's own.
---A function is trusted when it was created with no add-on on the stack. The others run as add-on code whatever they
---are registered from, so replacing them takes nothing away.
---During login a name that contains the add-on at work is taken as its own, and so are its delayed calls.
---@param name string
---@param callback function
---@param once boolean|nil
---@return string|nil
local function ownerOf(name, callback, once)
    if IsTrustedFunction(callback) then return nil end
    local owner = ownerByName[name] or ownerByCallback[callback]
    if owner then return owner end
    if current.name == "login" then
        local atWork = running or lastFound
        if atWork and string.find(name, atWork, 1, true) or running and once then return atWork end
    end
    owner = callerAddOn()
    if owner and not once then
        ownerByName[name], ownerByCallback[callback], lastFound = owner, owner, owner
    end
    return owner
end

-----------------------------------------------------------
-- Measuring
-----------------------------------------------------------

-- What measured callbacks inside the running one have already been charged with
local innerGrown, innerLua = 0, 0

---@param owner string
---@param callback function
---@return function measured Passes on the first four results: a LibAsync loop starts from that many
local function measured(owner, callback)
    return function(...)
        local rows, outerGrown, outerLua, outerOwner = current.rows, innerGrown, innerLua, running
        innerGrown, innerLua, running = 0, 0, owner
        local gaugeBefore, heapBefore = gauge(), heap("count")
        local result1, result2, result3, result4 = callback(...)
        local grown, lua = gauge() - gaugeBefore, zo_max(0, heap("count") - heapBefore) / 1024
        local row = rows[owner]
        if not row then
            row = { calls = 0, grew = 0, lua = 0 }
            rows[owner] = row
        end
        callCount = callCount + 1
        row.calls = row.calls + 1
        row.grew = row.grew + grown - innerGrown
        row.lua = row.lua + zo_max(0, lua - innerLua)
        innerGrown, innerLua, running = outerGrown + grown, outerLua + lua, outerOwner
        return result1, result2, result3, result4
    end
end

---Measured registrations by event (UPDATE for updates), then name. The game refuses a
---second registration under a name in use, so that one must not replace the first.
---@type table<number|string, table<string, boolean>>
local registered = {}
-- Time spent on registrations until the first EVENT_PLAYER_ACTIVATED
local loginMs = 0

---@param key number|string
---@param name string
local function release(key, name)
    if registered[key] then registered[key][name] = nil end
end

---@param key number|string|nil nil for an event this client does not have
---@param name string|nil
---@param callback function|nil
---@param once boolean|nil Whether the game drops the registration after one call
---@param replace fun(callback: function)
local function takeOver(key, name, callback, once, replace)
    if not (key and name and callback) then return end
    local startMs = GetGameTimeMilliseconds()
    seenCount = seenCount + 1
    local names = registered[key]
    local owner = not (names and names[name]) and ownerOf(name, callback, once)
    if owner then
        ownedCount = ownedCount + 1
        if not names then
            names = {}
            registered[key] = names
        end
        names[name] = true
        local replacement = measured(owner, callback)
        replace(once and function(...)
            release(key, name)
            replacement(...)
        end or replacement)
    end
    if current.name == "login" then loginMs = loginMs + GetGameTimeMilliseconds() - startMs end
end

local registerForEvent, unregisterForEvent = EVENT_MANAGER.RegisterForEvent, EVENT_MANAGER.UnregisterForEvent
local registerForUpdate, unregisterForUpdate = EVENT_MANAGER.RegisterForUpdate, EVENT_MANAGER.UnregisterForUpdate

-- SecurePostHook takes tables only, and the event manager is an engine object. Its
-- functions are looked up in this table.
local methods = getmetatable(EVENT_MANAGER).__index

SecurePostHook(methods, "RegisterForEvent", function(manager, name, event, callback, ...)
    local filters, count = { ... }, select("#", ...)
    takeOver(event, name, callback, nil, function(replacement)
        unregisterForEvent(manager, name, event)
        registerForEvent(manager, name, event, replacement, unpack(filters, 1, count))
    end)
end)
SecurePostHook(methods, "RegisterForUpdate", function(manager, name, intervalMs, callback, once)
    takeOver(UPDATE, name, callback, once, function(replacement)
        unregisterForUpdate(manager, name)
        registerForUpdate(manager, name, intervalMs, replacement, once and true or false)
    end)
end)
SecurePostHook(methods, "UnregisterForEvent", function(_, name, event) release(event, name) end)
SecurePostHook(methods, "UnregisterForUpdate", function(_, name) release(UPDATE, name) end)

-----------------------------------------------------------
-- LibAsync jobs
-- One scheduler callback runs the steps of every add-on that uses the library, so each step is measured by itself.
-- What stays with "LibAsync" is the scheduler and the final handlers.
-----------------------------------------------------------

---@type table<table, string>
local jobLabels = setmetatable({}, { __mode = "k" })

---Row of a job, by the name its add-on gave it. Numbers at the end only tell jobs of one kind apart.
---@param job table
---@return string
local function jobLabel(job)
    local label = jobLabels[job]
    if not label then
        local kind = tostring(job.name):gsub("%d+$", "")
        if job.name == tostring(job) then
            label = "LibAsync job without a name"
        elseif kind == "E" or kind == "EffectCB" then -- core/effect.lua
            label = "BattleScrolls async"
        else
            label = "LibAsync job " .. kind
        end
        jobLabels[job] = label
    end
    return label
end

local task = LibAsync.task
local call, callAfter = task.Call, task.Then

local function measuredCall(job, step)
    return call(job, measured(jobLabel(job), step))
end
task.Call = measuredCall

function task.Then(job, step)
    -- Goes through Call when nothing is queued yet, which must not measure the step a second time
    task.Call = call
    local result = callAfter(job, measured(jobLabel(job), step))
    task.Call = measuredCall
    return result
end

-- Queued while the files before this one loaded
for _, job in pairs(LibAsync.jobs) do
    for index, step in ipairs(job.callstack) do job.callstack[index] = measured(jobLabel(job), step) end
end

-----------------------------------------------------------
-- Phases and report
-----------------------------------------------------------

---@param callback function
local function onNextUpdate(callback)
    registerForUpdate(EVENT_MANAGER, "BattleScrollsGaugeSplit", 0, callback, true)
end

enter("login")
registerForEvent(EVENT_MANAGER, "BattleScrollsGaugeSplit", EVENT_PLAYER_ACTIVATED, function()
    -- Not here: the handlers of all add-ons share one second
    onNextUpdate(function()
        if current.name == "login" then enter("idle", true) end
    end)
end)
registerForEvent(EVENT_MANAGER, "BattleScrollsGaugeSplit", EVENT_PLAYER_COMBAT_STATE, function(_, inCombat)
    enter(inCombat and "combat" or "idle")
end)

---@param phase GaugeSplitPhase
local function printPhase(phase)
    ---@type { owner: string, row: GaugeSplitRow }[]
    local list = {}
    local attributed = 0
    for owner, row in pairs(phase.rows) do
        attributed = attributed + row.grew
        list[#list + 1] = { owner = owner, row = row }
    end
    table.sort(list, function(a, b)
        if a.row.grew ~= b.row.grew then return a.row.grew > b.row.grew end
        return a.owner < b.owner
    end)
    d(string.format("%s: gauge %+.2f, elsewhere %+.2f", phase.name, phase.total, phase.total - attributed))
    local made = phase.made
    if made then
        d(string.format("  after gc %+.2f: lua in use %+.2f, lua free %+.2f, native %+.2f",
            made.gauge, made.used, made.free, made.gauge - made.used - made.free))
    end
    for i = 1, zo_min(#list, MAX_ROWS) do
        local row = list[i].row
        d(string.format("  %s %+.2f (lua %.2f, %d calls)", list[i].owner, row.grew, row.lua, row.calls))
    end
end

---Says how far the splitter got (hooks reached, add-ons recognised, callbacks measured) and what it cost
local function printHealth()
    d(string.format("registrations seen %d, from add-ons %d, measured calls %d", seenCount, ownedCount, callCount))
    d(string.format("stacks printed %d, registrations took %d ms during login", stackCount, loginMs))
    if ownedCount > 0 or not stackWithoutAddOn then return end
    local count = 0
    for line in stackWithoutAddOn:gmatch("[^\n]+") do
        if not line:find("Locals>", 1, true) then
            count = count + 1
            if count > MAX_STACK_LINES then return end
            d("  " .. line)
        end
    end
end

---Goes on with the phase after something that is not part of it
---@param name string
---@param census GaugeSplitCensus|nil
local function resume(name, census)
    enter(name)
    startCensus = census
end

local function printReport()
    local phaseName = current.name
    enter("report", true) -- printing allocates too
    local census = startCensus
    local collections = BattleScrolls.startupCollectionsMs
    if collections then d("startup collections, ms: " .. table.concat(collections, ", ")) end
    printHealth()
    for _, phase in ipairs(phases) do
        if phase.name ~= "report" then printPhase(phase) end
    end
    resume(phaseName, census)
end

SLASH_COMMANDS["/gaugesplit"] = function(argument)
    local isReport = not argument or argument == ""
    onNextUpdate(isReport and printReport or function() enter(argument, true) end)
end

BattleScrolls = BattleScrolls or {}
BattleScrolls.gaugeSplit = {
    ---What /gaugesplit prints, for the debug block
    ---@return table
    getReport = function()
        resume(current.name, startCensus) -- brings the total up to date
        return { registrations = seenCount, fromAddOns = ownedCount, calls = callCount, stacks = stackCount,
            loginMs = loginMs, collectionsMs = BattleScrolls.startupCollectionsMs, phase = current.name, phases = phases }
    end,
}
