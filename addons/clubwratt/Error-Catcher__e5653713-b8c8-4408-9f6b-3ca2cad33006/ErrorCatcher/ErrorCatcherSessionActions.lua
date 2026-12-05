-- ErrorCatcherSessionActions.lua: a record of this UI load kept in the saved variables, and what the game
-- says about saving and about disabling add-ons
--
-- A crash leaves nothing behind but the saved variables as last written. This keeps one small record there
-- (who, where, when, the memory figures, whether a logout or a reload was asked for), updated in place, and
-- at the next UI load words what it finds: where the UI load before stood at its last save and how it
-- ended. It also asks the game to write this add-on's and the logger's saved variables first when it next
-- saves, so that a save outside a loading screen carries the newest lines.
local SessionActions = {}

local Log = ErrorCatcher.LogUtils
local GameUtils = ErrorCatcher.GameUtils
local SessionUtils = ErrorCatcher.SessionUtils
local TrailUtils = ErrorCatcher.TrailUtils
local MemoryUtils = ErrorCatcher.MemoryUtils
local ScanUtils = ErrorCatcher.ScanUtils
local WhoUtils = ErrorCatcher.WhoUtils

local EVENT_NAMESPACE = ErrorCatcher.name .. "_Session"
-- The saved variables asked to be written first: the record, and the log itself.
local SAVE_FIRST = { ErrorCatcher.name, "LibConsoleLogger" }
-- A priority save is asked for at most this often: every reading asks, so this is how often it is made.
local SAVE_REQUEST_SECONDS = 60
-- A moment worth saving at once (an arrival, a merchant opening) asks again this soon after the last request.
local URGENT_SAVE_SECONDS = 10
-- A save data write that takes this long is a line.
local SLOW_SAVE_SECONDS = 5
-- A logout or reload asked for longer ago than this did not happen.
local ASKED_SECONDS = 45
local MAX_SLOW_SAVE_LINES = 10
local MAX_SAVE_ERROR_LINES = 10
-- Lines for the game's add-on installer per UI load; past it its changes go to the trail only.
local MAX_INSTALL_LINES = 8
local MAX_LINE_CHARS = 220
-- Forced UI reloads worded ahead of an export, the newest first; and how long before they are worded again.
local MAX_FORCED_LINES = 3
local FORCED_AGAIN_SECONDS = 300
-- Add-ons named for their saved variables on disk.
local MAX_DISK_NAMES = 8
local MIN_DISK_MB = 0.05

---@return ErrorCatcherSessionRecord|nil
local function Record()
    return ErrorCatcher.state.session.record
end

---@return number seconds Since this UI load began
local function Age()
    return math.max(0, math.floor(GameUtils.GameClock() - ErrorCatcher.state.memory.startClock))
end
SessionActions.Age = Age

---Mark the record changed now: whatever the game writes next carries this moment as its last.
---@param record ErrorCatcherSessionRecord
---@return number wall
local function Touch(record)
    record.wall, record.gameClock, record.age = GameUtils.WallNow(), GameUtils.GameClock(), Age()
    return record.wall
end

---@param title string
---@param names string[]
local function WriteNames(title, names)
    for _, line in ipairs(ScanUtils.Pack(title, names, MAX_LINE_CHARS)) do
        Log.Line("%s", line)
    end
end

-- ------------------------------------------------------------------ the record

---Take a memory reading into the record.
---@param sample ErrorCatcherMemorySample
function SessionActions.Record(sample)
    local record = Record()
    if not record then
        return
    end
    record.wall, record.gameClock, record.age = sample.wall, sample.gameClock, sample.age
    record.used, record.capacity, record.heap = sample.used, sample.capacity, sample.heap
    record.pinsActive, record.pinsBuilt = sample.pinsActive, sample.pinsBuilt
    record.zone = sample.zone
    if not record.high or sample.used > record.high then
        record.high, record.highAge = sample.used, sample.age
    end
    if sample.heap and (not record.heapHigh or sample.heap > record.heapHigh) then
        record.heapHigh = sample.heap
    end
    -- A logout or reload that was asked for ends the UI load within seconds; one still here after this long
    -- was called off, and what ends the UI load later is something else.
    if record.logoutWall and sample.wall - record.logoutWall > ASKED_SECONDS then
        record.logoutWall, record.logoutQuit = nil, nil
    end
    if record.reloadWall and sample.wall - record.reloadWall > ASKED_SECONDS then
        record.reloadWall = nil
    end
end

---Put a few words on the record's trail: the last things done, which the UI load after reads back. The same
---words twice running are one entry. No line is written.
---@param what string
function SessionActions.Note(what)
    local record = Record()
    if not record then
        return
    end
    local session = ErrorCatcher.state.session
    if what == session.lastNote then
        return
    end
    session.lastNote = what
    if type(record.trail) ~= "table" then
        record.trail = {}
    end
    Touch(record)
    TrailUtils.Push(record.trail, TrailUtils.Entry(record.age, what), TrailUtils.MAX_ENTRIES)
end

---Keep a count of the UI's controls in the record, with the first of the UI load beside it.
---@param total number
function SessionActions.Controls(total)
    local record = Record()
    if record then
        record.controls = total
        record.controlsFirst = record.controlsFirst or total
    end
end

---Ask the game to write the record and the log first at its next save. Every reading asks, memory line or
---not (2026-11-30, console: 22 quiet minutes in a house wrote no memory line, no save was asked for, and the
---crash that ended them left nothing of them). When the console then saves is the game's own matter: the
---record counts the requests and the save data writes, and the UI load after words how they stood.
---@param urgent boolean|nil A moment worth saving at once: asked again sooner after the last request
function SessionActions.RequestSave(urgent)
    local state = ErrorCatcher.state
    local session = state.session
    local sv = state.savedVars
    if sv.prioritySave == false or session.saveCallFailed then
        return
    end
    local clock = GameUtils.GameClock()
    local wait = urgent == true and URGENT_SAVE_SECONDS or SAVE_REQUEST_SECONDS
    if session.saveAskedAt and clock - session.saveAskedAt < wait then
        return
    end
    session.saveAskedAt = clock
    local manager = GameUtils.AddOnManager()
    if not manager then
        return
    end
    -- Marked before the call and cleared after: a call that raises past pcall is then not made again.
    if sv.prioritySaveTrying then
        session.saveCallFailed = true
        Log.Once("save:failed", "priority save: the last call did not return, so none is made (/ec save on tries again)")
        return
    end
    sv.prioritySaveTrying = true
    local asked = true
    for _, name in ipairs(SAVE_FIRST) do
        local ok = pcall(function()
            manager:RequestAddOnSavedVariablesPrioritySave(name)
        end)
        asked = asked and ok
    end
    sv.prioritySaveTrying = nil
    if asked then
        -- No line: the record counts the requests, and the UI load after words them.
        local record = Record()
        if record then
            record.asks = (record.asks or 0) + 1
            record.askWall = GameUtils.WallNow()
        end
    else
        session.saveCallFailed = true
        Log.Once("save:failed", "priority save: the game has no such call here")
    end
end

---@param enabled boolean
function SessionActions.SetPrioritySave(enabled)
    local state = ErrorCatcher.state
    state.savedVars.prioritySave = enabled
    state.savedVars.prioritySaveTrying = nil
    state.session.saveCallFailed = false
    state.session.saveAskedAt = nil
    if enabled then
        SessionActions.RequestSave()
    end
end

---Put the crash a record tells of on the list the saved variables keep, and say where the list stands.
---@param sv ErrorCatcherSavedVars
---@param record ErrorCatcherSessionRecord
---@param now ErrorCatcherMoment
local function NoteCrash(sv, record, now)
    if type(sv.crashes) ~= "table" then
        sv.crashes = {}
    end
    sv.crashCount = math.max(type(sv.crashCount) == "number" and sv.crashCount or 0, #sv.crashes) + 1
    local entry = SessionUtils.CrashEntry(record, now, sv.crashCount)
    SessionUtils.AddCrash(sv.crashes, entry, SessionUtils.MAX_CRASHES)
    Log.Line("crash #%d on record: between that save and the game starting again lay %s (it started again at %s)",
        entry.number, SessionUtils.Span(entry.window), GameUtils.WallClock(now.wall - now.gameClock))
    Log.Line("%s", SessionUtils.CrashSummary(sv.crashes, sv.crashCount, GameUtils.WallClock))
end

---The crashes on record as lines: the sum, then each, the newest first.
---@return string[]
function SessionActions.DescribeCrashes()
    local sv = ErrorCatcher.state.savedVars
    local crashes = type(sv.crashes) == "table" and sv.crashes or {}
    local lines = { SessionUtils.CrashSummary(crashes, type(sv.crashCount) == "number" and sv.crashCount or 0, GameUtils.WallClock) }
    for index = #crashes, 1, -1 do
        lines[#lines + 1] = SessionUtils.CrashLine(crashes[index], GameUtils.WallClock)
    end
    return lines
end

---Put a UI reload nobody asked for on the list the saved variables keep: on the screen it is the game
---switching every add-on off, and the log's couple of hundred lines lose its record within a few logins.
---@param sv ErrorCatcherSavedVars
---@param record ErrorCatcherSessionRecord
local function NoteForced(sv, record)
    if type(sv.forced) ~= "table" then
        sv.forced = {}
    end
    sv.forcedCount = math.max(type(sv.forcedCount) == "number" and sv.forcedCount or 0, #sv.forced) + 1
    sv.forced[#sv.forced + 1] = ErrorCatcher.WhoActions.ForcedEntry(record, sv.forcedCount)
    while #sv.forced > WhoUtils.MAX_FORCED do
        table.remove(sv.forced, 1)
    end
    Log.Line("forced UI reload #%d on record: the last %d are kept and go out with every export (/ec forced lists them)",
        sv.forcedCount, #sv.forced)
end

---The forced UI reloads on record as lines, the newest first.
---@param max number|nil
---@return string[]
function SessionActions.DescribeForced(max)
    local sv = ErrorCatcher.state.savedVars
    local forced = type(sv.forced) == "table" and sv.forced or {}
    local lines = {}
    for index = #forced, math.max(1, #forced - (max or #forced) + 1), -1 do
        lines[#lines + 1] = WhoUtils.ForcedLine(forced[index], GameUtils.WallClock)
    end
    return lines
end

---Word the forced UI reloads on record into the log, unless that was done minutes ago: run ahead of an
---export, so that it carries them whatever the log has let go of since.
function SessionActions.WriteForced()
    local session = ErrorCatcher.state.session
    local clock = GameUtils.GameClock()
    if session.forcedWrittenAt and clock - session.forcedWrittenAt < FORCED_AGAIN_SECONDS then
        return
    end
    local lines = SessionActions.DescribeForced(MAX_FORCED_LINES)
    -- With them what the files of each add-on took on this UI load: its line at load is the sum alone when
    -- the shares read as on the UI load before.
    for _, line in ipairs(#lines > 0 and ErrorCatcher.WhoActions.DescribeFiles() or {}) do
        lines[#lines + 1] = line
    end
    if #lines > 0 then
        session.forcedWrittenAt = clock
        for _, line in ipairs(lines) do
            Log.Line("%s", line)
        end
    end
end

---Have every export of the library begin by wording the forced UI reloads on record. On entering the world,
---when the library has loaded.
function SessionActions.HookExport()
    local session = ErrorCatcher.state.session
    local library = rawget(_G, "LibConsoleLogger")
    if session.exportHooked or type(library) ~= "table" or type(library.Export) ~= "function" then
        return
    end
    session.exportHooked = true
    local original = library.Export
    local function Export(...)
        pcall(SessionActions.WriteForced)
        return original(...)
    end
    library.Export = Export
    if library.E == original then
        library.E = Export
    end
end

---At this add-on's own load event, once its saved variables are attached: word the record the UI load before
---left, then begin this one's.
function SessionActions.Start()
    local state = ErrorCatcher.state
    local sv = state.savedVars
    local now = { wall = GameUtils.WallNow(), gameClock = GameUtils.GameClock() }
    -- The record's work by add-on is worded with its events named, which reads the game: in a pcall of its own.
    local ok, who = pcall(function()
        return ErrorCatcher.WhoActions.RecordLine(sv.session)
    end)
    local lines, crashed = SessionUtils.Previous(sv.session, now, GameUtils.WallClock,
        { brief = not Log.DetailOn(), who = ok and type(who) == "string" and who or nil })
    for _, line in ipairs(lines) do
        Log.Line("%s", line)
    end
    -- Read off the record before this UI load's takes its place: RunMemory words the run with it.
    state.session.arrival = SessionUtils.Arrival(sv.session, now)
    if crashed then
        NoteCrash(sv, sv.session, now)
    end
    if state.session.arrival.forced then
        GameUtils.Guard("Session.NoteForced", NoteForced)(sv, sv.session)
    end
    local number = (type(sv.loadCount) == "number" and sv.loadCount or 0) + 1
    sv.loadCount = number
    local record = {
        loadNumber = number,
        version = ErrorCatcher.version,
        character = GameUtils.CharacterName(),
        zone = GameUtils.ZoneName(),
        loadWall = now.wall,
        wall = now.wall,
        gameClock = now.gameClock,
        age = Age(),
        savesStarted = 0,
        savesCompleted = 0,
    }
    sv.session = record
    state.session.record = record
    Log.Line("this UI load: #%d on record, %s, %s (game clock %.1f s)", number, record.character,
        GameUtils.WallClock(now.wall), now.gameClock)
end

---Take this UI load into the record of the run of the game, and word its memory against the run's first UI
---load. At this add-on's load event, once the pool was read there.
---@param pool number The add-on pool at this add-on's load event, MB
---@param file number|nil The pool when this add-on's files ran
---@param heap number|nil The Lua heap at this add-on's load event
function SessionActions.RunMemory(pool, file, heap)
    local state = ErrorCatcher.state
    local record, arrival = Record(), state.session.arrival
    if not record or not arrival then
        return
    end
    local run, line = SessionUtils.RunStep(state.savedVars.run, arrival, { load = record.loadNumber, pool = pool, file = file, heap = heap })
    state.savedVars.run = run
    Log.Line("%s", line)
end

-- ------------------------------------------------------------------ how a UI load ends

local function OnActivated()
    local record = Record()
    if record then
        record.activatedWall = GameUtils.WallNow()
        record.wall, record.gameClock = record.activatedWall, GameUtils.GameClock()
        record.zone = GameUtils.ZoneName()
        record.character = GameUtils.CharacterName()
        SessionActions.Note("arrived in " .. record.zone)
    end
    -- Asked at once: a save soon after an arrival tells a crash in the loading screen from one after it.
    SessionActions.RequestSave(true)
end

local function OnDeactivated()
    local record = Record()
    if record then
        SessionActions.Note("left " .. GameUtils.ZoneName())
        record.deactivatedWall = GameUtils.WallNow()
        record.wall, record.gameClock, record.age = record.deactivatedWall, GameUtils.GameClock(), Age()
    end
end

---@param quit any
local function NoteLogout(quit)
    local record = Record()
    if record then
        record.logoutWall = GameUtils.WallNow()
        record.logoutQuit = quit == true
        record.wall, record.gameClock, record.age = record.logoutWall, GameUtils.GameClock(), Age()
    end
end

local function NoteReload()
    local record = Record()
    if record then
        record.reloadWall = GameUtils.WallNow()
        record.wall, record.gameClock, record.age = record.reloadWall, GameUtils.GameClock(), Age()
    end
end

-- ------------------------------------------------------------------ saving

local function OnSaveStart()
    local session = ErrorCatcher.state.session
    session.saveStartedAt = GameUtils.GameClock()
    local record = Record()
    if record then
        record.savesStarted = (record.savesStarted or 0) + 1
        record.writeWall = Touch(record)
        if record.askWall and record.writeWall - record.askWall <= SessionUtils.AFTER_ASK_SECONDS then
            record.savesAfterAsk = (record.savesAfterAsk or 0) + 1
        end
    end
end

local function OnSaveComplete()
    local session = ErrorCatcher.state.session
    local record = Record()
    if record then
        record.savesCompleted = (record.savesCompleted or 0) + 1
    end
    local startedAt = session.saveStartedAt
    session.saveStartedAt = nil
    if startedAt then
        local took = GameUtils.GameClock() - startedAt
        if took >= SLOW_SAVE_SECONDS and session.slowSaves < MAX_SLOW_SAVE_LINES then
            session.slowSaves = session.slowSaves + 1
            Log.Line("save data: a write took %.1f s, %d s after UI load", took, Age())
        end
    end
end

---@return string
local function SaveCounts()
    local session = ErrorCatcher.state.session
    local record = Record()
    local started, completed = record and record.savesStarted or 0, record and record.savesCompleted or 0
    if session.saveStartedAt then
        return string.format("save data writes this UI load: %d started / %d completed, one under way for %.1f s",
            started, completed, GameUtils.GameClock() - session.saveStartedAt)
    end
    return string.format("save data writes this UI load: %d started / %d completed", started, completed)
end
SessionActions.SaveCounts = SaveCounts

---@param manager any
---@return string|nil
local function DiskTotals(manager)
    local used = GameUtils.ManagerRead(manager, "GetTotalUserAddOnSavedVariablesDiskUsageMB")
    local capacity = GameUtils.ManagerRead(manager, "GetTotalUserAddOnSavedVariablesDiskCapacityMB")
    if type(used) ~= "number" then
        return nil
    end
    local text = string.format("saved variables on disk: %.2f/%s MB", used, type(capacity) == "number" and string.format("%d", capacity) or "?")
    local unused = GameUtils.ManagerRead(manager, "GetTotalUnusedAddOnSavedVariablesDiskUsageMB")
    if type(unused) == "number" and unused >= MIN_DISK_MB then
        text = text .. string.format(", %.2f of it left by add-ons no longer installed", unused)
    end
    return text
end

---@param errorType any
---@param note fun(label: string) Writes a memory reading under a label
local function OnSaveLoadError(errorType, note)
    local session = ErrorCatcher.state.session
    session.saveErrors = session.saveErrors + 1
    if session.saveErrors > MAX_SAVE_ERROR_LINES then
        return
    end
    -- The line first: what is read after it could fail, and this is the one that matters.
    Log.Line("SAVE/LOAD ERROR from the game: %s, %d s after UI load; %s",
        SessionUtils.SaveLoadErrorName(errorType, _G), Age(), SaveCounts())
    note("save/load error")
    local manager = GameUtils.AddOnManager()
    local disk = manager and DiskTotals(manager) or nil
    if disk then
        Log.Line("at the save/load error: %s", disk)
    end
end

-- ------------------------------------------------------------------ add-ons the game disabled

---@param manager any
---@return string[] names
local function ForceDisabled(manager)
    local names = {}
    local count = GameUtils.ManagerRead(manager, "GetNumForceDisabledAddOns")
    for index = 1, type(count) == "number" and count or 0 do
        local name, _shouldNotify, title = GameUtils.ManagerRead(manager, "GetForceDisabledAddOnInfo", index)
        names[#names + 1] = tostring(type(name) == "string" and name ~= "" and name or title)
    end
    table.sort(names)
    return names
end

---Write the add-ons the game has force-disabled, when the list differs from the last one written.
local function WriteForceDisabled()
    local manager = GameUtils.AddOnManager()
    if not manager then
        return
    end
    local names = ForceDisabled(manager)
    local joined = table.concat(names, ", ")
    local session = ErrorCatcher.state.session
    if joined == session.forceDisabled then
        return
    end
    session.forceDisabled = joined
    if #names == 0 then
        Log.Line("add-ons the game force-disabled: none any more")
    else
        WriteNames(string.format("add-ons the game force-disabled (%d)", #names), names)
    end
end

---Which add-ons are enabled, against the UI load before; the saved variables on disk; what the game has
---disabled. Run in a queued step of its own, after the add-on list was read.
function SessionActions.ReadAddOns()
    local state = ErrorCatcher.state
    local sv = state.savedVars
    local enabled = state.load.enabled
    local character = GameUtils.CharacterName()
    if enabled then
        local before = type(sv.enabled) == "table" and sv.enabled or nil
        local added, removed = SessionUtils.EnabledDiff(before and before.names, enabled)
        Log.Line("%s", SessionUtils.EnabledHeading(#enabled, character, before, #added + #removed > 0))
        if before then
            WriteNames("enabled now, not on the UI load before", added)
            WriteNames("enabled on the UI load before, not now", removed)
        end
        local names = {}
        for index, name in ipairs(enabled) do
            names[index] = name
        end
        sv.enabled = { character = character, names = names }
        -- The run's first UI load keeps how many were enabled; a later one whose number differs says so,
        -- since its memory figures then differ for that reason too.
        local run, record = sv.run, Record()
        if type(run) == "table" and type(run.first) == "table" then
            if record and run.first.load == record.loadNumber then
                run.first.enabled = #enabled
            else
                local line = SessionUtils.RunEnabledLine(run.first, #enabled)
                if line then
                    Log.Line("%s", line)
                end
            end
        end
    end

    -- From here in the order of what matters most: a call the game refuses outright ends the step.
    if GameUtils.Read("ShouldWarnConsoleAddOnMemoryLimit") == true then
        Log.Line("the game holds a notice: add-ons ran out of their memory and were disabled")
    end
    if GameUtils.Read("ShouldWarnConsoleAddOnSavedVariableLimit") == true then
        Log.Line("the game holds a notice: saved variables failed to save for lack of disk space")
    end
    WriteForceDisabled()

    local manager = GameUtils.AddOnManager()
    if not manager then
        return
    end
    -- Detail: the room the saved variables take changes little from one UI load to the next.
    local totals = Log.DetailOn() and DiskTotals(manager) or nil
    if totals then
        Log.Line("%s", totals)
        local uses = {}
        local count = GameUtils.ManagerRead(manager, "GetNumAddOns")
        for index = 1, type(count) == "number" and count or 0 do
            local megabytes = GameUtils.ManagerRead(manager, "GetUserAddOnSavedVariablesDiskUsageMB", index)
            if type(megabytes) == "number" and megabytes >= MIN_DISK_MB then
                local name = GameUtils.ManagerRead(manager, "GetAddOnInfo", index)
                uses[#uses + 1] = { name = tostring(name), megabytes = megabytes }
            end
        end
        WriteNames("largest saved variables, MB", MemoryUtils.Largest(uses, MAX_DISK_NAMES, MIN_DISK_MB))
    end
end

-- ------------------------------------------------------------------ wiring

---Follow the calls that end a UI load. At file scope, with the other hooks.
---@return string[] installed Names of the functions followed
function SessionActions.Install()
    local installed = {}
    if GameUtils.SecureHookGlobal("ReloadUI", "Session.ReloadUI", NoteReload) then
        installed[#installed + 1] = "ReloadUI"
    end
    if GameUtils.SecureHookGlobal("Logout", "Session.Logout", function() NoteLogout(false) end) then
        installed[#installed + 1] = "Logout"
    end
    if GameUtils.SecureHookGlobal("Quit", "Session.Quit", function() NoteLogout(true) end) then
        installed[#installed + 1] = "Quit"
    end
    return installed
end

---@param note fun(label: string) Writes a memory reading under a label
function SessionActions.Register(note)
    local function On(eventName, label, handler)
        -- An event this client lacks reads nil and is left out.
        local event = _G[eventName]
        if event ~= nil then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAMESPACE, event, GameUtils.Guard(label, handler))
        end
    end
    On("EVENT_PLAYER_ACTIVATED", "Session.OnActivated", OnActivated)
    On("EVENT_PLAYER_DEACTIVATED", "Session.OnDeactivated", OnDeactivated)
    On("EVENT_LOGOUT_DEFERRED", "Session.OnLogoutDeferred", function(_event, _deferMilliseconds, quit)
        NoteLogout(quit)
    end)
    On("EVENT_LOGOUT_DISALLOWED", "Session.OnLogoutDisallowed", function()
        local record = Record()
        if record then
            record.logoutWall, record.logoutQuit = nil, nil
        end
    end)
    On("EVENT_SAVE_DATA_START", "Session.OnSaveStart", OnSaveStart)
    On("EVENT_SAVE_DATA_COMPLETE", "Session.OnSaveComplete", OnSaveComplete)
    On("EVENT_SLD_SAVE_LOAD_ERROR", "Session.OnSaveLoadError", function(_event, errorType)
        OnSaveLoadError(errorType, note)
    end)
    On("EVENT_CONSOLE_ADD_ONS_MEMORY_LIMIT_REACHED", "Session.OnMemoryLimit", function()
        SessionActions.Note("ADD-ON MEMORY LIMIT REACHED")
        Log.Line("the game says add-ons ran out of their memory: it disables them now, %d s after UI load", Age())
        note("add-on memory limit reached")
    end)
    -- The console installs add-on updates on its own. Whether it says so here while the player is in the
    -- world is what these lines are for: the trail keeps the last of them for the UI load after.
    On("EVENT_MOD_INSTALL_STATE_CHANGED", "Session.OnInstallState", function(_event, installState)
        local name = SessionUtils.InstallStateName(installState, _G)
        SessionActions.Note("add-on installer: " .. name)
        local session = ErrorCatcher.state.session
        session.installLines = session.installLines + 1
        if session.installLines <= MAX_INSTALL_LINES then
            Log.Line("the game's add-on installer says an add-on is now: %s, %d s after UI load%s", name, Age(),
                session.installLines == MAX_INSTALL_LINES and " (further changes go to the trail only)" or "")
        end
        SessionActions.RequestSave(true)
    end)
    On("EVENT_CONSOLE_ADD_ONS_SAVED_VARIABLES_LIMIT_REACHED", "Session.OnSavedVariablesLimit", function()
        Log.Line("the game says saved variables failed to save for lack of disk space, %d s after UI load", Age())
        local manager = GameUtils.AddOnManager()
        local disk = manager and DiskTotals(manager) or nil
        if disk then
            Log.Line("at that notice: %s", disk)
        end
    end)
    On("EVENT_ADDONS_DISABLED_STATE_CHANGED", "Session.OnDisabledState", function(_event, forceDisabled)
        SessionActions.Note("add-ons force-disabled=" .. tostring(forceDisabled))
        Log.Once("disabled:" .. tostring(forceDisabled), "the game changed whether add-ons are disabled: force-disabled=%s, %d s after UI load",
            tostring(forceDisabled), Age())
    end)
    On("EVENT_CONSOLE_ADDONS_DISABLED_STATE_CHANGED", "Session.OnConsoleDisabledState", function(_event, disabled)
        SessionActions.Note("console add-ons disabled=" .. tostring(disabled))
        Log.Once("consoleDisabled:" .. tostring(disabled), "the game changed whether console add-ons are disabled: disabled=%s, %d s after UI load",
            tostring(disabled), Age())
    end)
    On("EVENT_FORCE_DISABLED_ADDONS_UPDATED", "Session.OnForceDisabled", WriteForceDisabled)
end

ErrorCatcher.SessionActions = SessionActions
