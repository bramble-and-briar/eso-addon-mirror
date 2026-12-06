-- ErrorCatcherWhoActions.lua: whose memory and whose time it is, by add-on, while the add-ons load and arrive
--
-- The game switches every add-on off when their memory runs out, and gives one figure for all of them. Two
-- places tell one add-on's code from another's:
--   * its files. Every add-on's files run before the first load event, in one block. While that block runs
--     a watch on new globals reads the pool each time one is defined; the rise since the global before is
--     the work of the files that ran in between, and the stack says whose file defines it.
--   * its callbacks. Events and updates are registered with the event manager; while a login lasts, a
--     callback an add-on registers is put inside one that reads the pool, the Lua heap and the add-ons'
--     time before and after it.
-- Both end with the login: the watch at this add-on's own load event, the callbacks' reading some seconds
-- into the world, when the event manager's own functions are put back. The shares live in the record of
-- the UI load, so one the game ends seconds in leaves them for the UI load after.
--
-- At the game's low memory warning the Lua collector is run at once: the warning is the last thing the game
-- says before it switches the add-ons off, and what the collector gives back is room.
local WhoActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local WhoUtils = ErrorCatcher.WhoUtils
local SessionActions = ErrorCatcher.SessionActions

-- The game's own, as they are when this file runs: the watch on new globals and the registering functions
-- run inside every add-on's code, where a later add-on may have put its own in place of one of these.
local rawset, rawget, pcall, type, next, tostring = rawset, rawget, pcall, type, next, tostring
local setmetatable, getmetatable = setmetatable, getmetatable

local OWN = ErrorCatcher.name
-- The stack is looked up for a new global when the pool rose this much since the global before, MB ...
local FILE_LOOKUP_MB = 0.02
-- ... or after this many new globals without a look.
local FILE_LOOKUP_EVERY = 16
-- Stack lookups while the files run, and new globals followed; past either the watch goes on without, or ends.
local MAX_FILE_LOOKUPS = 1500
local MAX_GLOBALS = 40000
-- Stack lookups for callbacks registered during one login.
local MAX_CALL_LOOKUPS = 800
-- Past this much add-on time in the frame under way no stack is looked up, and the watch on new globals
-- ends: the game runs no more add-on code in a frame that reaches 1000 ms, and add-ons are loading in it.
local LOOKUP_CPU_MS = 600
-- Collections run at the game's warnings in one UI load.
local MAX_COLLECTS = 4
-- That collection is two passes; one with this much add-on time behind it in the frame, none with this much.
local WARN_ONE_PASS_CPU_MS = 600
local WARN_SKIP_CPU_MS = 850
-- While a login lasts the collector is run when the pool stands this far above where the last collection
-- left it (or above this add-on's load event), MB; so many times a UI load; and only in a frame that has
-- this much add-on time or less behind it, since a collection takes its time out of the frame's.
local EASE_STEP_MB = 10
local MAX_EASES = 3
local EASE_CPU_MS = 300
local CALL_LATER = "CallLaterFunction"
local MAX_NAME_CHARS = 60
local PROBE_NAME = OWN .. "_WhoProbe"
local MAX_LINE_CHARS = 800

-- The game's readers, looked up once: a call in every callback reads them.
local readPool, readCpu = nil, nil

---@return ErrorCatcherWho
local function Who()
    return ErrorCatcher.state.who
end

---@return number
local function Heap()
    return collectgarbage("count") / 1024
end

-- ------------------------------------------------------------------ the files

---The first three bytes of a global's name as one number: add-ons name their globals alike, so a name that
---begins otherwise is where another add-on's file may have begun.
---@param key any
---@return number
local function Prefix(key)
    if type(key) ~= "string" then
        return -1
    end
    local a, b, c = string.byte(key, 1, 3)
    return (a or 0) * 65536 + (b or 0) * 256 + (c or 0)
end

---A new global was defined: the pool's rise since the one before, and whose it is.
---@param files ErrorCatcherWhoFiles
---@param key any
---@param filled boolean The value is a table that holds something
local function FileStep(files, key, filled)
    local pool = readPool()
    if type(pool) ~= "number" then
        return
    end
    local grown = pool - files.last
    files.count = files.count + 1
    files.since = files.since + 1
    local before = files.current
    local prefix = Prefix(key)
    local by = before
    -- The rise is counted to the add-on before, and read at another add-on's first global.
    local handed = false
    local due = before == nil or grown >= FILE_LOOKUP_MB or prefix ~= files.prefix or files.since >= FILE_LOOKUP_EVERY
    if due then
        -- Read whether or not a lookup is left to make: the watch itself takes its time out of the frame's.
        local cpu = readCpu and readCpu() or 0
        if type(cpu) == "number" and cpu >= LOOKUP_CPU_MS then
            files.ended = string.format("the watch ended at %d new globals, with %d ms of add-on time in the frame: the shares hold the files up to there", files.count, cpu)
            due = false
        end
    end
    if due and files.traces < MAX_FILE_LOOKUPS then
        files.traces = files.traces + 1
        files.since = 0
        local first = WhoUtils.Owners(GameUtils.Traceback(), OWN)
        if first then
            files.current = first
            -- Where another add-on's file begins, the rise up to its first global is the last lines of the
            -- add-on before (a table filled under its own name defines no global), unless that first global
            -- is itself a filled table.
            if before == nil or first == before or filled then
                by = first
            else
                handed = true
            end
        elseif filled then
            -- A filled table with no add-on on the stack is one the game read for an add-on, its saved
            -- variables as a rule: under the global's own name, so no neighbour is charged with it.
            by = string.sub(tostring(key), 1, MAX_NAME_CHARS) .. " (a table with no add-on on the stack)"
        end
        -- Any other global with no add-on on the stack (a named control of an add-on's XML) stays with the
        -- add-on before.
    end
    files.prefix = prefix
    by = by or files.current
    if by then
        files.by[by] = (files.by[by] or 0) + grown
        if grown >= WhoUtils.MIN_STEP_MB then
            WhoUtils.KeepStep(files.steps, tostring(key), grown, handed and (by .. ", read at " .. files.current .. "'s first global") or by)
        end
    else
        files.early = files.early + grown
    end
    -- What this step itself allocated is left out of the next one's rise.
    local after = readPool()
    files.last = type(after) == "number" and after or pool
end

---Stop watching new globals; the metatable is taken off only while it is still this add-on's.
---@param files ErrorCatcherWhoFiles
local function EndWatch(files)
    if not files.watching then
        return
    end
    files.watching = false
    local meta = files.meta
    if not meta or getmetatable(_G) ~= meta then
        return
    end
    -- An add-on that put a key of its own on this metatable keeps it: only this add-on's function goes, and
    -- the metatable with it when nothing else is on it.
    if rawget(meta, "__newindex") == files.newindex then
        rawset(meta, "__newindex", nil)
    end
    if next(meta) == nil then
        pcall(setmetatable, _G, nil)
    end
end

---Watch new globals from here to the first load event of any add-on.
local function BeginFiles()
    local files = Who().files
    if getmetatable(_G) ~= nil then
        files.note = "the globals have a metatable already, so the files are not followed"
        return
    end
    local pool = readPool()
    if type(pool) ~= "number" then
        return
    end
    files.last = pool
    files.newindex = function(globals, key, value)
        -- First, whatever follows: the global is defined as it would be.
        rawset(globals, key, value)
        if files.watching then
            if files.count >= MAX_GLOBALS then
                files.ended = string.format("the watch ended at %d new globals: the shares hold the files up to there", MAX_GLOBALS)
            else
                pcall(FileStep, files, key, type(value) == "table" and next(value) ~= nil)
            end
            if files.ended then
                EndWatch(files)
                files.note = files.ended
            end
        end
    end
    files.meta = { __newindex = files.newindex }
    local ok, err = pcall(setmetatable, _G, files.meta)
    if ok and getmetatable(_G) == files.meta then
        files.watching, files.began = true, true
    else
        files.meta = nil
        files.note = "the globals take no metatable here (" .. tostring(err) .. "), so the files are not followed"
    end
end

---At the first load event of any add-on: every add-on's files have run. The last rise goes to the last
---add-on, and the watch on new globals is taken off. From here to this add-on's own load event the pool
---holds the load events and saved variables of the add-ons before it, which are no file's.
function WhoActions.FilesOver()
    local files = Who().files
    if not files.began or files.over then
        return
    end
    files.over = true
    local watching = files.watching
    local replaced = watching and getmetatable(_G) ~= files.meta
    -- First, whatever the reading below does: the metatable comes off.
    EndWatch(files)
    local ok, pool = pcall(readPool)
    files.endPool = ok and type(pool) == "number" and pool or nil
    if watching and files.endPool then
        -- The last rise goes to the last add-on seen; with none seen, to no add-on.
        local rise = files.endPool - files.last
        if files.current then
            files.by[files.current] = (files.by[files.current] or 0) + rise
        else
            files.early = files.early + rise
        end
    end
    -- A watch that ended early (files.ended) leaves the shares up to where it ended: the sum falls short of
    -- the files' whole rise by what came after, which the note says.
    if replaced then
        files.note = "another add-on put a metatable of its own on the globals after this one: where it does not pass new globals on, the last add-on's share holds what came after"
    end
end

---At this add-on's own load event: sum the shares.
---@param files ErrorCatcherWhoFiles
local function EndFiles(files)
    if not files.began or files.done then
        return
    end
    WhoActions.FilesOver()
    local pool = readPool()
    if type(pool) == "number" and files.endPool then
        files.tail = pool - files.endPool
    end
    if files.count == 0 then
        files.note = "no new global was seen, so the game does not ask the globals' metatable here"
    end
    local total = files.early
    for _, megabytes in pairs(files.by) do
        total = total + megabytes
    end
    files.total = total
    files.done = true
end

---The files' shares as lines; nil when they were not followed.
---@return string[]|nil
function WhoActions.DescribeFiles()
    local files = Who().files
    if not files.done then
        return files.note and { "files: " .. files.note } or nil
    end
    local lines = WhoUtils.FilesLines(files, true)
    if files.early >= WhoUtils.MIN_NAMED_MB then
        lines[1] = lines[1] .. string.format("; %s MB before any add-on was seen on the stack", WhoUtils.Signed(files.early))
    end
    if files.tail and math.abs(files.tail) >= WhoUtils.MIN_NAMED_MB then
        lines[1] = lines[1] .. string.format("; then %s MB up to this add-on's own load event (load events and saved variables of the add-ons before it)", WhoUtils.Signed(files.tail))
    end
    if files.note then
        lines[#lines + 1] = "files: " .. files.note
    end
    return lines
end

-- ------------------------------------------------------------------ the callbacks

---The table the event manager's functions are looked up in; nil where they cannot be replaced.
---@return table|nil
local function Methods()
    local manager = rawget(_G, "EVENT_MANAGER")
    if manager == nil then
        return nil
    end
    local meta = getmetatable(manager)
    if type(meta) == "table" and type(rawget(meta, "__index")) == "table" then
        return rawget(meta, "__index")
    end
    if type(manager) == "table" then
        return manager
    end
    return nil
end

---After a callback returned: what it took. Its results pass through untouched.
---@param calls ErrorCatcherWhoCalls
---@param slot ErrorCatcherWhoSlot
---@param key string
---@param what any
---@param pool number
---@param heap number
---@param cpu number
---@param ... any
---@return any ...
local function After(calls, slot, key, what, pool, heap, cpu, ...)
    calls.active = nil
    calls.last = key
    WhoUtils.Count(slot, what, (readPool() or pool) - pool, Heap() - heap, (readCpu and readCpu() or cpu) - cpu)
    return ...
end

---An add-on's callback inside one that reads what it takes. No pcall: an error in the callback reaches the
---game as it did before, and the reading under way is let go at the next frame.
---@param calls ErrorCatcherWhoCalls
---@param callback function
---@param slot ErrorCatcherWhoSlot
---@param key string
---@param what any The event's code, or the update's name
---@return function
local function Measured(calls, callback, slot, key, what)
    return function(...)
        -- Outside a login, and inside another add-on's callback (an event raised from within one), the
        -- callback runs as it is: a tail call, so nothing of this add-on stays on its stack.
        if not calls.measuring or calls.active then
            return callback(...)
        end
        calls.active = key
        local pool = readPool() or 0
        return After(calls, slot, key, what, pool, Heap(), readCpu and readCpu() or 0, callback(...))
    end
end

---The callback to register in an add-on's place; nil for one of the game's, of this add-on, or one whose
---add-on could not be told.
---@param calls ErrorCatcherWhoCalls
---@param name any The namespace of an event, or an update's name
---@param arg any The event's code, or the update's interval
---@param callback function
---@param isUpdate boolean
---@return function|nil
local function Wrap(calls, name, arg, callback, isUpdate)
    if type(name) ~= "string" or string.find(name, OWN, 1, true) == 1 then
        return nil
    end
    -- Only a callback the game says is an add-on's: one of the game's own inside this add-on's function
    -- would run untrusted.
    if GameUtils.IsTrusted(callback) ~= false then
        return nil
    end
    local later = isUpdate and string.find(name, CALL_LATER, 1, true) == 1
    local key = calls.names[name]
    if key == nil then
        local cpu = readCpu and readCpu() or 0
        if calls.lookups >= MAX_CALL_LOOKUPS or (type(cpu) == "number" and cpu >= LOOKUP_CPU_MS) then
            calls.missed = calls.missed + 1
            return nil
        end
        calls.lookups = calls.lookups + 1
        key = WhoUtils.Key(WhoUtils.Owners(GameUtils.Traceback(), OWN)) or false
        -- A name is registered by one add-on as a rule, so it is looked up once; zo_callLater makes a new
        -- name with every call.
        if not later then
            calls.names[name] = key
        end
    end
    if not key then
        return nil
    end
    local slot = calls.slots[key]
    if not slot then
        slot = WhoUtils.Slot()
        calls.slots[key] = slot
    end
    -- An update is named by its name, cut short: the shares are saved with the record.
    return Measured(calls, callback, slot, key, isUpdate and (later and "zo_callLater" or string.sub(name, 1, MAX_NAME_CHARS)) or arg)
end

---One of the event manager's registering functions with this add-on's reading put around the callback.
---@param calls ErrorCatcherWhoCalls
---@param original function
---@param isUpdate boolean
---@return function
local function Replace(calls, original, isUpdate)
    return function(self, name, arg, callback, ...)
        if calls.watching and type(callback) == "function" then
            local ok, wrapped = pcall(Wrap, calls, name, arg, callback, isUpdate)
            if ok and wrapped then
                callback = wrapped
            end
        end
        return original(self, name, arg, callback, ...)
    end
end

---Put the event manager's own functions back, where they are still this add-on's.
local function Uninstall()
    local calls = Who().calls
    calls.watching = false
    local methods = calls.methods
    if not methods then
        return
    end
    for name, original in pairs(calls.originals) do
        if rawget(methods, name) == calls.replaced[name] then
            pcall(rawset, methods, name, original)
        end
    end
    calls.methods = nil
end

---Follow what add-ons register from here on.
local function InstallCalls()
    local calls = Who().calls
    if not ErrorCatcher.state.trustApi then
        calls.note = "the game does not say here which functions are its own, so callbacks are not followed"
        return
    end
    local methods = Methods()
    if not methods then
        calls.note = "the event manager's functions cannot be replaced here, so callbacks are not followed"
        return
    end
    calls.methods = methods
    for _, name in ipairs({ "RegisterForEvent", "RegisterForUpdate" }) do
        local original = rawget(methods, name)
        if type(original) == "function" then
            local replaced = Replace(calls, original, name == "RegisterForUpdate")
            if pcall(rawset, methods, name, replaced) and rawget(methods, name) == replaced then
                calls.originals[name], calls.replaced[name] = original, replaced
            end
        end
    end
    if next(calls.originals) == nil then
        calls.methods = nil
        calls.note = "the event manager's functions cannot be replaced here, so callbacks are not followed"
        return
    end
    -- One registration through the replaced function and back out: should the game refuse it, its own
    -- functions go back at once and every add-on registers as before.
    local ok, err = pcall(function()
        EVENT_MANAGER:RegisterForUpdate(PROBE_NAME, 3600000, function() end)
        EVENT_MANAGER:UnregisterForUpdate(PROBE_NAME)
    end)
    if not ok then
        Uninstall()
        calls.note = "a registration through this add-on failed (" .. tostring(err) .. "), so callbacks are not followed"
        return
    end
    calls.installed, calls.watching, calls.measuring = true, true, true
end

-- The codes of events as their names, for the few a line names.
local eventNames = nil

---@param code number
---@return string|nil
local function EventName(code)
    return eventNames and eventNames[code] or nil   -- false for a code looked for and not found
end

---Find the names of the events the shares name: one pass over the globals, kept for the UI load.
---@param slots table<string, ErrorCatcherWhoSlot>|nil
local function ReadEventNames(slots)
    if type(slots) ~= "table" or type(zo_insecurePairs) ~= "function" then
        return
    end
    local wanted, any = {}, false
    for _, slot in pairs(slots) do
        if type(slot) == "table" and type(slot.at) == "number" and (eventNames == nil or eventNames[slot.at] == nil) then
            wanted[slot.at], any = true, true
        end
    end
    if not any then
        return
    end
    eventNames = eventNames or {}
    for name, value in zo_insecurePairs(_G) do
        if wanted[value] and type(name) == "string" and string.find(name, "EVENT_", 1, true) == 1 then
            eventNames[value] = name
        end
    end
    -- A code no global names is looked for once.
    for code in pairs(wanted) do
        if eventNames[code] == nil then
            eventNames[code] = false
        end
    end
end

---The shares of the callbacks so far, as words; nil when none was counted.
---@return string|nil
function WhoActions.DescribeLogin()
    local calls = Who().calls
    local pool = readPool and readPool() or nil
    pcall(ReadEventNames, calls.slots)
    local total = calls.endPool or pool
    return WhoUtils.LoginWords(calls.slots, type(total) == "number" and calls.basePool and (total - calls.basePool) or nil, EventName)
end

---A record's shares as a line, with its events named: for the UI load after.
---@param record any
---@return string|nil
function WhoActions.RecordLine(record)
    if type(record) ~= "table" then
        return nil
    end
    pcall(ReadEventNames, record.who)
    return WhoUtils.RecordLine(record, EventName)
end

---What is kept of a UI load the game ended by a reload nobody asked for.
---@param record ErrorCatcherSessionRecord
---@param number number
---@return table
function WhoActions.ForcedEntry(record, number)
    pcall(ReadEventNames, record.who)
    return WhoUtils.ForcedEntry(record, number, EventName)
end

-- ------------------------------------------------------------------ the game's warning

---Run the Lua collector; twice where the frame has the time, since the first pass leaves what its
---finalizers let go of.
---@param twice boolean
---@return number|nil pool The add-on pool after it
local function Collect(twice)
    collectgarbage("collect")
    if twice then
        collectgarbage("collect")
    end
    return readPool and readPool() or nil
end

---Every frame while a login lasts, with the pool as read: when it stands a step above where the last
---collection left it, run the collector, and say what that gave back. The add-ons' arrival takes 20 to 30 MB
---within seconds and the game switches them all off at its limit; what of that rise is garbage the collector
---has not come to yet is room, and what is not is some add-on's to keep, which the line tells apart.
---@param pool number
function WhoActions.OnPool(pool)
    local who = Who()
    local floor = who.easeFloor
    if not floor or pool < floor + EASE_STEP_MB then
        return
    end
    if who.eases >= MAX_EASES or ErrorCatcher.state.savedVars.collect == false then
        who.easeFloor = nil
        return
    end
    local cpu = readCpu and readCpu() or 0
    if type(cpu) ~= "number" or cpu > EASE_CPU_MS then
        return
    end
    who.eases = who.eases + 1
    local heap = Heap()
    collectgarbage("collect")
    local after = readPool and readPool() or pool
    local took = (readCpu and readCpu() or cpu) - cpu
    who.easeFloor = after
    local age = SessionActions.Age()
    local record = ErrorCatcher.state.session.record
    if record then
        record.eased = record.eased or {}
        record.eased[#record.eased + 1] = { age = age, from = pool, to = after }
    end
    Log.Line("collection %d s after UI load, with the add-on pool %.1f MB above %s: took it from %.1f to %.1f MB (Lua heap %.1f -> %.1f MB, %d ms of add-on time)",
        age, pool - floor, who.eases == 1 and "this add-on's load event" or "the collection before", pool, after, heap, Heap(), took)
end

---At the game's low memory warning: whose callback it came in, and a collection at once.
---@param used number The megabytes the warning named
function WhoActions.OnWarning(used)
    local who = Who()
    local calls = who.calls
    local warn = {
        mb = used,
        age = SessionActions.Age(),
        read = readPool and readPool() or nil,
        during = calls.active or nil,
        last = calls.last,
    }
    local heapBefore = Heap()
    local sv = ErrorCatcher.state.savedVars
    -- The warning comes at the height of an arrival, and a collection takes its time out of the frame's:
    -- one pass in a frame the add-ons have taken much of, none in one they have nearly used up.
    local cpu = readCpu and readCpu() or 0
    cpu = type(cpu) == "number" and cpu or 0
    local skipped = ""
    if ErrorCatcher.intrusive and sv.collect ~= false and who.collects < MAX_COLLECTS then
        if cpu >= WARN_SKIP_CPU_MS then
            skipped = string.format("; no collection, with %d ms of add-on time in the frame", cpu)
        else
            who.collects = who.collects + 1
            local ok, after = pcall(Collect, cpu < WARN_ONE_PASS_CPU_MS)
            if ok and type(after) == "number" then
                warn.after = after
            end
        end
    end
    local record = ErrorCatcher.state.session.record
    if record then
        record.warn = warn
    end
    Log.Line("at that warning: %s%s%s", WhoUtils.WarnWords(warn) or "?",
        warn.after and string.format(" (Lua heap %.1f -> %.1f MB)", heapBefore, Heap()) or "", skipped)
end

-- ------------------------------------------------------------------ wiring

---At file scope, last of this add-on's own steps: from here the files and the callbacks of the add-ons that
---load after it are followed.
function WhoActions.Begin()
    readPool = GameUtils.Global("GetTotalUserAddOnMemoryPoolUsageMB")
    readCpu = GameUtils.Global("GetTotalUserAddOnCPUTimeUsedNowMS")
    if not readPool then
        return
    end
    if not ErrorCatcher.intrusive then
        return
    end
    -- Each in a pcall of its own: one the game refuses leaves the other.
    local ok, err = pcall(InstallCalls)
    if not ok then
        pcall(Uninstall)
        Who().calls.note = "following callbacks failed (" .. tostring(err) .. ")"
    end
    ok, err = pcall(BeginFiles)
    if not ok then
        Who().files.note = "following the files failed (" .. tostring(err) .. ")"
    end
end

---At this add-on's own load event, once the record of this UI load is begun: the files are done.
function WhoActions.Start()
    local who = Who()
    local files, calls = who.files, who.calls
    EndFiles(files)
    local lines = WhoActions.DescribeFiles()
    if lines then
        -- The shares read much the same on every UI load: in full when they differ once rounded to whole
        -- megabytes, otherwise the sum alone.
        if not files.done or Log.ChangedSinceLastLoad("files", WhoUtils.FilesLines(files, false)) then
            for _, line in ipairs(lines) do
                Log.Line("%s", string.sub(line, 1, MAX_LINE_CHARS))
            end
        else
            Log.Line("files: add-on pool %s MB while the files of the add-ons after this one ran, by add-on as on the UI load before (/ec files lists them)",
                WhoUtils.Signed(files.total or 0))
        end
    end
    who.easeFloor = ErrorCatcher.intrusive and readPool and readPool() or nil
    -- "/ec who off": the callbacks are left alone from here; the saved variables that say so come only now.
    if ErrorCatcher.state.savedVars.who == false then
        Uninstall()
        calls.measuring = false
        calls.installed = false
        return
    end
    local record = ErrorCatcher.state.session.record
    calls.basePool = who.easeFloor
    if record and calls.installed then
        -- The record's own table, changed in place by every call: no copy is made to save it.
        record.who = calls.slots
        record.whoBase = calls.basePool
    end
    if calls.note and Log.ChangedSinceLastLoad("whoNote", { calls.note }) then
        Log.Line("callbacks: %s", calls.note)
    end
end

---Every frame: a reading left under way by a callback that raised is let go.
function WhoActions.OnFrame()
    Who().calls.active = nil
end

---Some seconds into the world, once: the login is over. The shares are worded, and the event manager's own
---functions are put back.
function WhoActions.WriteLogin()
    local calls = Who().calls
    if calls.written then
        return
    end
    calls.written = true
    calls.measuring = false
    Who().easeFloor = nil
    calls.endPool = readPool and readPool() or nil
    Uninstall()
    if not calls.installed then
        return
    end
    local words = WhoActions.DescribeLogin()
    if words then
        Log.Line("login work by add-on, from this add-on's load event to %d s after UI load: %s%s", SessionActions.Age(),
            string.sub(words, 1, MAX_LINE_CHARS),
            calls.missed > 0 and string.format("; %d callbacks were not followed (registered past the %d this add-on looks up, or in a frame with %d ms of add-on time behind it)", calls.missed, MAX_CALL_LOOKUPS, LOOKUP_CPU_MS) or "")
    else
        Log.Line("login work by add-on: no callback of an add-on was seen running (%d registrations looked up)", calls.lookups)
    end
end

---@param enabled boolean
function WhoActions.SetEnabled(enabled)
    ErrorCatcher.state.savedVars.who = enabled
    if not enabled then
        Who().calls.measuring = false
        Uninstall()
    end
end

ErrorCatcher.WhoActions = WhoActions
