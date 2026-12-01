-- ErrorCatcherSessionUtils.lua: how the UI load before this one ended, read off the record it saved (pure)
--
-- Saved variables are written at a loading screen, a logout and a UI reload; a crash writes nothing. So the
-- record a UI load finds is the state at the last save before it, and the two clocks say what came between:
-- the wall clock runs on always, the game's clock restarts with the game.
local SessionUtils = {}

-- The two clocks may drift this far apart between two UI loads of one run of the game.
SessionUtils.CLOCK_SLACK_SECONDS = 30
-- A save data write that begins this soon after a priority save request is counted as following it.
SessionUtils.AFTER_ASK_SECONDS = 15

local SAVE_LOAD_ERRORS = {
    "SLD_ERROR_ALLOW_OVERWRITE",
    "SLD_ERROR_FAILED_LOAD",
    "SLD_ERROR_FAILED_SAVE",
    "SLD_ERROR_FILE_CORRUPT",
    "SLD_ERROR_NO_SAVE_CREATED",
    "SLD_ERROR_NO_SAVE_DEVICE_SELECTED",
    "SLD_ERROR_OUT_OF_SPACE",
    "SLD_ERROR_SAVE_DEST_REMOVED",
}

---The name of a save/load error code, as the game's constants have it.
---@param code any
---@param globals table
---@return string
function SessionUtils.SaveLoadErrorName(code, globals)
    for _, name in ipairs(SAVE_LOAD_ERRORS) do
        if code ~= nil and globals[name] == code then
            return name
        end
    end
    return "error " .. tostring(code)
end

---Whether a saved record can be read.
---@param record any
---@return boolean
function SessionUtils.IsRecord(record)
    return type(record) == "table" and type(record.wall) == "number" and type(record.gameClock) == "number"
end

-- A game clock this young at a UI load is a game just started: the first UI load of a run comes a minute or
-- two after the game starts (2026-11-30, console: 38, 50, 84 and 113 s).
SessionUtils.FRESH_START_SECONDS = 300

SessionUtils.RUN_RESTARTED = "restarted"
SessionUtils.RUN_FRESH = "fresh"
SessionUtils.RUN_SAME = "same"
SessionUtils.RUN_AWAY = "away"
SessionUtils.RUN_UNCLEAR = "unclear"

---Which run of the game the UI load after a record belongs to. The game's clock restarts with the game and
---stands still while the console sleeps (2026-11-30, console: a console put to sleep resumes the same run),
---so only a clock below the record's proves a restart. A crash early in a run leaves a record with a small
---clock, which the run after has passed by the time its UI loads: there the clocks read like a sleep longer
---than the run had lasted, and a clock only minutes old settles it for a restart.
---@param record ErrorCatcherSessionRecord
---@param now ErrorCatcherMoment
---@return string run "restarted" | "fresh" (started again, going by a clock only minutes old) | "same" | "away" (the console slept in between) | "unclear" (a sleep longer than the run had lasted before its last save, or a crash and a restart that stood a while: the clocks read the same)
---@return number stood Seconds the game's clock stood still between the record's last save and now
function SessionUtils.Run(record, now)
    if now.gameClock < record.gameClock then
        return SessionUtils.RUN_RESTARTED, 0
    end
    local stood = (now.wall - record.wall) - (now.gameClock - record.gameClock)
    if math.abs(stood) <= SessionUtils.CLOCK_SLACK_SECONDS then
        return SessionUtils.RUN_SAME, 0
    end
    -- By its clock this run of the game began then. Before the record's last save: the same run for certain.
    local began = now.wall - now.gameClock
    if began < record.wall - SessionUtils.CLOCK_SLACK_SECONDS then
        return SessionUtils.RUN_AWAY, stood
    end
    if now.gameClock < SessionUtils.FRESH_START_SECONDS then
        return SessionUtils.RUN_FRESH, stood
    end
    return SessionUtils.RUN_UNCLEAR, stood
end

---Where a record stood when it was last saved.
---@param record ErrorCatcherSessionRecord
---@return string kind "reload" | "loading" | "before" | "zone"
---@return string where In words
function SessionUtils.Where(record)
    local zone = record.zone or "?"
    if record.reloadWall then
        return "reload", "a UI reload (the UI load after it left no record)"
    end
    -- A record saved between leaving a zone and arriving in the next was saved by that loading screen.
    local left, arrived = record.deactivatedWall, record.activatedWall
    if left and (not arrived or left >= arrived) then
        return "loading", "the loading screen leaving " .. zone
    end
    if not arrived then
        return "before", "before the world was entered"
    end
    return "zone", string.format("%d s into %s", math.max(0, record.wall - arrived), zone)
end

---@param seconds number
---@return string
local function Span(seconds)
    seconds = math.max(0, math.floor(seconds + 0.5))
    if seconds < 120 then
        return string.format("%d s", seconds)
    end
    if seconds < 7200 then
        return string.format("%d min", math.floor(seconds / 60 + 0.5))
    end
    return string.format("%.1f h", seconds / 3600)
end
SessionUtils.Span = Span

---How the UI load that left the record ended.
---@param record ErrorCatcherSessionRecord
---@param now ErrorCatcherMoment
---@return string verdict, boolean crashed No logout came before the game was started again
function SessionUtils.Ended(record, now)
    local run, stood = SessionUtils.Run(record, now)
    if record.logoutWall then
        local how = record.logoutQuit and "a quit" or "a logout"
        if run == SessionUtils.RUN_RESTARTED or run == SessionUtils.RUN_FRESH then
            return how .. ", and the game was started again since", false
        end
        if run == SessionUtils.RUN_SAME then
            return how .. " (character select or another character), the game kept running", false
        end
        return how .. ", and the console slept or the game was started again since", false
    end
    if run == SessionUtils.RUN_SAME then
        if record.reloadWall then
            return "a UI reload asked from Lua (/reloadui, the add-on manager or an add-on), the game kept running", false
        end
        return "a UI reload with no logout and no reload call seen: one the game forced, or one made where this add-on cannot see", false
    end
    if run == SessionUtils.RUN_AWAY then
        return string.format("NO LOGOUT AND NO RESTART: the game's clock ran on but stood still for %s of the %s since the last save, "
            .. "so the console slept in between and the UI loaded again after it (a disconnect). Not a crash",
            Span(stood), Span(now.wall - record.wall)), false
    end
    if run == SessionUtils.RUN_UNCLEAR then
        return string.format("A SLEEP OR A CRASH, the clocks cannot say which: either the console slept longer than the run had lasted "
            .. "before its last save, or the game crashed, was started again and stood %s before this UI load. Not counted as a crash",
            Span(now.gameClock)), false
    end
    local started = "THE GAME WAS STARTED AGAIN WITH NO LOGOUT ON RECORD"
    if run == SessionUtils.RUN_FRESH then
        started = string.format("%s, going by its clock of %s (a console that slept in the first minutes of a run reads the same)",
            started, Span(now.gameClock))
    end
    if record.reloadWall then
        return started .. ". The last save was a UI reload; the UI load after it "
            .. "left no record, so it ended before its first save: a crash, or the game closed from the dashboard", true
    end
    local restart = started .. ": a crash, or the game closed from the dashboard. "
    local kind, where = SessionUtils.Where(record)
    if kind == "loading" then
        return string.format("%sThe last save was %s, so it ended in that loading screen or in the zone after it", restart, where), true
    end
    if kind == "before" then
        return restart .. "The last save came before the world was entered; what followed it is lost", true
    end
    return string.format("%sThe last save came %s, outside a loading screen (the game saved in the middle of the zone); what followed it is lost",
        restart, where), true
end

---The record of the UI load before this one, as lines.
---@param record any What the saved variables held; anything but a record reads as none
---@param now ErrorCatcherMoment
---@param wallClock fun(stamp: number): string
---@return string[] lines
---@return boolean crashed It ended in a crash
function SessionUtils.Previous(record, now, wallClock)
    if not SessionUtils.IsRecord(record) then
        return { "UI load before this one: no record (the first run of this version, or the saved variables were lost)" }, false
    end
    local figures = {}
    if type(record.used) == "number" then
        local pool = string.format("add-on pool %.1f/%s MB", record.used,
            type(record.capacity) == "number" and string.format("%d", record.capacity) or "?")
        if type(record.high) == "number" and record.high > record.used + 0.05 then
            pool = pool .. string.format(" (highest %.1f)", record.high)
        end
        figures[#figures + 1] = pool
    end
    if type(record.heap) == "number" then
        local heap = string.format("Lua heap %.1f MB", record.heap)
        if type(record.heapHigh) == "number" and record.heapHigh > record.heap + 0.05 then
            heap = heap .. string.format(" (highest %.1f)", record.heapHigh)
        end
        figures[#figures + 1] = heap
    end
    if type(record.pinsBuilt) == "number" then
        figures[#figures + 1] = string.format("map pins %d in use / %d built", record.pinsActive or 0, record.pinsBuilt)
    end
    if type(record.controls) == "number" then
        local controls = string.format("controls %d", record.controls)
        if type(record.controlsFirst) == "number" and record.controls > record.controlsFirst then
            controls = controls .. string.format(" (%d more than at its first count)", record.controls - record.controlsFirst)
        end
        figures[#figures + 1] = controls
    end
    local writes = string.format("save data writes %d started / %d completed", record.savesStarted or 0, record.savesCompleted or 0)
    if type(record.asks) == "number" and record.asks > 0 then
        writes = writes .. string.format(", %d of them within %d s of one of %d priority save requests",
            record.savesAfterAsk or 0, SessionUtils.AFTER_ASK_SECONDS, record.asks)
    end
    figures[#figures + 1] = writes

    local lines = {
        string.format("UI load before this one (#%s, v%s): %s in %s, last saved %s, %s before this load and %s after its own start: %s",
            tostring(record.loadNumber or "?"), tostring(record.version or "?"), tostring(record.character or "?"),
            tostring(record.zone or "?"), wallClock(record.wall), Span(now.wall - record.wall),
            Span(record.age or 0), table.concat(figures, ", ")),
    }
    -- How the save that left this record stood to the console's own writes and to the requests: over a few
    -- crashes this says what makes the console save.
    local stood = {}
    if type(record.writeWall) == "number" then
        stood[#stood + 1] = string.format("%s after the last save data write began", Span(record.wall - record.writeWall))
    end
    if type(record.askWall) == "number" then
        stood[#stood + 1] = string.format("%s after the last priority save request", Span(record.wall - record.askWall))
    end
    if #stood > 0 then
        lines[#lines + 1] = "that save came " .. table.concat(stood, " and ")
    end
    if type(record.trail) == "table" and #record.trail > 0 then
        lines[#lines + 1] = "before that save, newest first: " .. ErrorCatcher.TrailUtils.Words(record.trail, ErrorCatcher.TrailUtils.MAX_ENTRIES)
    end
    local verdict, crashed = SessionUtils.Ended(record, now)
    lines[#lines + 1] = "it ended by " .. verdict
    return lines, crashed
end

-- ------------------------------------------------------------------ the crashes on record
-- The log is a ring: a crash's lines are gone from it within days. The crashes themselves are kept in the
-- saved variables, a short entry each, so that what they have in common (a loading screen, one zone, one
-- screen on the trail) shows however long ago the first was.

-- Crashes kept; the count runs on past it.
SessionUtils.MAX_CRASHES = 12
-- Entries of the record's trail kept with a crash.
SessionUtils.CRASH_TRAIL = 5

local CRASH_KINDS = { "loading", "zone", "before", "reload" }
local CRASH_KIND_WORDS = {
    loading = "last saved by a loading screen",
    zone = "in the middle of a zone",
    before = "before the world was entered",
    reload = "by a UI reload",
}

---What is kept of a crash: the record's last save, and how long after it the game started again.
---@param record ErrorCatcherSessionRecord The record the crashed UI load left
---@param now ErrorCatcherMoment
---@param number number Its place in the count
---@return ErrorCatcherCrash
function SessionUtils.CrashEntry(record, now, number)
    local kind, where = SessionUtils.Where(record)
    local strings = {}
    for _, entry in ipairs(type(record.trail) == "table" and record.trail or {}) do
        if type(entry) == "string" then
            strings[#strings + 1] = entry
        end
    end
    local trail = {}
    for index = math.max(1, #strings - SessionUtils.CRASH_TRAIL + 1), #strings do
        trail[#trail + 1] = strings[index]
    end
    return {
        number = number,
        wall = record.wall,
        character = tostring(record.character or "?"),
        kind = kind,
        where = where,
        age = record.age or 0,
        -- By its clock the game started again then: the crash lies between the save and that moment.
        window = math.max(0, math.floor(now.wall - now.gameClock - record.wall)),
        used = record.used,
        heap = record.heap,
        load = record.loadNumber,
        trail = trail,
    }
end

---Add a crash to the list, letting go of the oldest past the cap.
---@param crashes ErrorCatcherCrash[]
---@param entry ErrorCatcherCrash
---@param max number
function SessionUtils.AddCrash(crashes, entry, max)
    crashes[#crashes + 1] = entry
    while #crashes > max do
        table.remove(crashes, 1)
    end
end

---One crash as a line.
---@param entry ErrorCatcherCrash
---@param wallClock fun(stamp: number): string
---@return string
function SessionUtils.CrashLine(entry, wallClock)
    local saved = (entry.kind == "zone" or entry.kind == "before") and tostring(entry.where) or ("by " .. tostring(entry.where))
    local figures = {}
    if type(entry.used) == "number" then
        figures[#figures + 1] = string.format("add-on pool %.1f MB", entry.used)
    end
    if type(entry.heap) == "number" then
        figures[#figures + 1] = string.format("Lua heap %.1f MB", entry.heap)
    end
    return string.format("#%s %s: %s, last saved %s, %s into its UI load; the game started again within %s; %s%sbefore it: %s",
        tostring(entry.number or "?"), type(entry.wall) == "number" and wallClock(entry.wall) or "?", tostring(entry.character or "?"), saved,
        Span(type(entry.age) == "number" and entry.age or 0), Span(type(entry.window) == "number" and entry.window or 0),
        table.concat(figures, ", "), #figures > 0 and "; " or "",
        ErrorCatcher.TrailUtils.Words(entry.trail, SessionUtils.CRASH_TRAIL))
end

---The crashes on record, summed up by where each was last saved.
---@param crashes any What the saved variables held; anything but a list reads as none
---@param total number Crashes counted, kept or not
---@param wallClock fun(stamp: number): string
---@return string
function SessionUtils.CrashSummary(crashes, total, wallClock)
    if type(crashes) ~= "table" or #crashes == 0 then
        return "crashes on record: none"
    end
    local counts = {}
    for _, entry in ipairs(crashes) do
        counts[entry.kind] = (counts[entry.kind] or 0) + 1
    end
    local parts = {}
    for _, kind in ipairs(CRASH_KINDS) do
        if counts[kind] then
            parts[#parts + 1] = string.format("%d %s", counts[kind], CRASH_KIND_WORDS[kind])
        end
    end
    local first = crashes[1]
    return string.format("crashes on record: %d (the last %d kept, since %s): %s; /ec crashes lists them",
        math.max(total, #crashes), #crashes, type(first.wall) == "number" and wallClock(first.wall) or "?", table.concat(parts, ", "))
end

---Which add-ons are enabled now and were not on the UI load before, and the other way round.
---@param previous string[]|nil
---@param current string[]
---@return string[] added, string[] removed Sorted
function SessionUtils.EnabledDiff(previous, current)
    local was, is = {}, {}
    for _, name in ipairs(previous or {}) do was[name] = true end
    for _, name in ipairs(current) do is[name] = true end
    local added, removed = {}, {}
    for name in pairs(is) do
        if not was[name] then added[#added + 1] = name end
    end
    for name in pairs(was) do
        if not is[name] then removed[#removed + 1] = name end
    end
    table.sort(added)
    table.sort(removed)
    return added, removed
end

---The heading of the enabled add-ons, against the UI load before.
---@param count number
---@param character string
---@param before ErrorCatcherEnabledRecord|nil
---@param changed boolean
---@return string
function SessionUtils.EnabledHeading(count, character, before, changed)
    if not before or type(before.names) ~= "table" then
        return string.format("add-ons enabled: %d on %s", count, character)
    end
    local beforeCharacter = tostring(before.character or "?")
    if not changed then
        return string.format("add-ons enabled: %d on %s, the same set as the UI load before (on %s)", count, character, beforeCharacter)
    end
    return string.format("add-ons enabled: %d on %s; the UI load before (on %s) had %d", count, character, beforeCharacter, #before.names)
end

ErrorCatcher.SessionUtils = SessionUtils
