if not BattleScrollsEnvironment.enabled then return end

-- Personal playground module: splits the growth of the shared console Add-On
-- Memory gauge by the add-on whose callback was running when it grew.
--   /gaugesplit           what grew since login, during login, combat and idle apart
--   /gaugesplit <name>    start a phase of that name (e.g. "journal" before opening it);
--                         the next combat or /gaugesplit idle ends it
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
-- the engine itself. Work that runs through LibAsync is charged to LibAsync, whoever
-- queued it. Allocations that reuse free space do not move the gauge. "lua" is what
-- the callbacks added to the Lua heap, garbage included: gauge growth with next to
-- no lua beside it is native memory.
--
-- The report counts the registrations it saw, those with an add-on on the stack and the measured calls, and
-- prints a stack without one if no add-on was ever found, so that an empty split can be told from a broken one.
--
-- Every registration prints a call stack, which is garbage right after. Most of them
-- happen during login, so that phase reads a little high. debug.traceback is the only
-- function of the debug library that add-ons are given.
local ACCOUNTS = { ["@Semigroup"] = true, ["@Semigroup1329"] = true }
if not ACCOUNTS[GetDisplayName()] then return end

local gauge = GetTotalUserAddOnMemoryPoolUsageMB
local heap = collectgarbage

local OWN_FILE = "gaugesplit.lua:"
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

---@type GaugeSplitPhase[]
local phases = {}
---@type GaugeSplitPhase
local current
local phaseStart = 0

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
local function enter(name)
    local now = gauge()
    if current then current.total = current.total + now - phaseStart end
    current, phaseStart = phaseOf(name), now
end

-----------------------------------------------------------
-- Whose callback is it
-----------------------------------------------------------

---@type string[]|nil
local folders

---The add-on folder in a traceback line. Long paths arrive cut from the left
---("...ground/combat/state.lua"), so the first piece may be only the tail of the name.
---@param line string
---@return string|nil
local function folderOf(line)
    local folder = line:match("AddOns/([^/]+)/")
    if folder then return folder end
    if line:sub(1, 3) ~= "..." then return nil end
    if not folders then
        folders = {}
        local manager = GetAddOnManager()
        for i = 1, manager:GetNumAddOns() do folders[i] = (manager:GetAddOnInfo(i)) end
    end
    local head = line:match("^%.%.%.([^/]*)/") or ""
    for _, name in ipairs(folders) do
        if line:find("/" .. name .. "/", 1, true) then return name end
        if #head >= 5 and name:sub(-#head) == head then return name end
    end
end

-- Registrations that reached the hooks, those an add-on was found for, and calls of measured callbacks
local seenCount, ownedCount, callCount = 0, 0, 0
---@type string|nil
local stackWithoutAddOn

---The add-on nearest to the registration on the call stack, nil when there is none.
---Under each function the client also lists its locals between <Locals> and </Locals>, with
---functions printed as a path. Those say nothing about who called, and the game's own code can
---hold an add-on's function in a local. A local can hold a whole traceback too, hence the depth.
---@return string|nil
local function callerAddOn()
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

-----------------------------------------------------------
-- Measuring
-----------------------------------------------------------

-- What measured callbacks inside the running one have already been charged with
local innerGrown, innerLua = 0, 0

---@param owner string
---@param callback function
---@return function
local function measured(owner, callback)
    return function(...)
        local rows, outerGrown, outerLua = current.rows, innerGrown, innerLua
        innerGrown, innerLua = 0, 0
        local gaugeBefore, heapBefore = gauge(), heap("count")
        callback(...)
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
        innerGrown, innerLua = outerGrown + grown, outerLua + lua
    end
end

---Measured registrations by event (UPDATE for updates), then name. The game refuses a
---second registration under a name in use, so that one must not replace the first.
---@type table<number|string, table<string, boolean>>
local registered = {}

---@param key number|string
---@param name string
---@param callback function|nil
---@param replace fun(callback: function)
local function takeOver(key, name, callback, replace)
    if not callback then return end
    seenCount = seenCount + 1
    local names = registered[key]
    if names and names[name] then return end
    local owner = callerAddOn()
    if not owner then return end
    ownedCount = ownedCount + 1
    if not names then
        names = {}
        registered[key] = names
    end
    names[name] = true
    replace(measured(owner, callback))
end

---@param key number|string
---@param name string
local function release(key, name)
    if registered[key] then registered[key][name] = nil end
end

local registerForEvent, unregisterForEvent = EVENT_MANAGER.RegisterForEvent, EVENT_MANAGER.UnregisterForEvent
local registerForUpdate, unregisterForUpdate = EVENT_MANAGER.RegisterForUpdate, EVENT_MANAGER.UnregisterForUpdate

-- SecurePostHook takes tables only, and the event manager is an engine object. Its
-- functions are looked up in this table.
local methods = getmetatable(EVENT_MANAGER).__index

SecurePostHook(methods, "RegisterForEvent", function(manager, name, event, callback, ...)
    local filters, count = { ... }, select("#", ...)
    takeOver(event, name, callback, function(replacement)
        unregisterForEvent(manager, name, event)
        registerForEvent(manager, name, event, replacement, unpack(filters, 1, count))
    end)
end)
SecurePostHook(methods, "RegisterForUpdate", function(manager, name, intervalMs, callback)
    takeOver(UPDATE, name, callback, function(replacement)
        unregisterForUpdate(manager, name)
        registerForUpdate(manager, name, intervalMs, replacement)
    end)
end)
SecurePostHook(methods, "UnregisterForEvent", function(_, name, event) release(event, name) end)
SecurePostHook(methods, "UnregisterForUpdate", function(_, name) release(UPDATE, name) end)

-----------------------------------------------------------
-- Phases and report
-----------------------------------------------------------

enter("login")
registerForEvent(EVENT_MANAGER, "BattleScrollsGaugeSplit", EVENT_PLAYER_ACTIVATED, function()
    if current.name == "login" then enter("idle") end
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
    for i = 1, zo_min(#list, MAX_ROWS) do
        local row = list[i].row
        d(string.format("  %s %+.2f (lua %.2f, %d calls)", list[i].owner, row.grew, row.lua, row.calls))
    end
end

---Says how far the splitter got: hooks reached, add-ons recognised, callbacks measured
local function printHealth()
    d(string.format("registrations seen %d, from add-ons %d, measured calls %d", seenCount, ownedCount, callCount))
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

SLASH_COMMANDS["/gaugesplit"] = function(argument)
    if argument and argument ~= "" then
        enter(argument)
        return
    end
    local running = current.name
    enter("report") -- printing allocates too
    local collections = BattleScrolls.startupCollectionsMs
    if collections then d("startup collections, ms: " .. table.concat(collections, ", ")) end
    printHealth()
    for _, phase in ipairs(phases) do
        if phase.name ~= "report" then printPhase(phase) end
    end
    enter(running)
end
