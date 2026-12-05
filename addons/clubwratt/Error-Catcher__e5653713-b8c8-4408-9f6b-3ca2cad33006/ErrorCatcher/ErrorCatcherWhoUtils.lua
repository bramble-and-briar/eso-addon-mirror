-- ErrorCatcherWhoUtils.lua: whose memory and whose time it is, by add-on (pure)
--
-- The game gives one memory figure and one time figure for every add-on together. A share per add-on is read
-- off two places an add-on's code can be told apart at: the new globals its files define while they run, and
-- the callbacks it registers with the event manager. This file ranks and words those shares.
local WhoUtils = {}

-- A share below this is counted with the others, not named.
WhoUtils.MIN_NAMED_MB = 0.3
WhoUtils.MIN_NAMED_MS = 20
-- A single step (the pool's rise up to one new global) worth naming by its global.
WhoUtils.MIN_STEP_MB = 0.5
WhoUtils.MAX_STEPS = 5
WhoUtils.MAX_NAMES = 6
WhoUtils.MAX_TIMES = 4
-- The forced UI reloads kept in the saved variables.
WhoUtils.MAX_FORCED = 4

---The add-ons with a frame in a trace, innermost first, one's own left out: the first, and the next one that
---differs from it. Read off the text without building frames: this runs while other add-ons load.
---@param trace any
---@param own string This add-on's folder
---@return string|nil first, string|nil second
function WhoUtils.Owners(trace, own)
    if type(trace) ~= "string" or trace == "" then
        return nil, nil
    end
    local first = nil
    -- A console: "percache:/AddOnsManaged/<listing id>/<AddOn>/File.lua".
    for name in string.gmatch(trace, "AddOnsManaged/[^/\r\n]+/([^/\r\n]+)/") do
        if name ~= own then
            if not first then
                first = name
            elseif name ~= first then
                return first, name
            end
        end
    end
    if first then
        return first, nil
    end
    -- A PC: "user:/AddOns/<AddOn>/File.lua". The game's own "/EsoUI/PregameAndIngame/AddOns/" has no "user:".
    for name in string.gmatch(trace, "user:/AddOns/([^/\r\n]+)/") do
        if name ~= own then
            if not first then
                first = name
            elseif name ~= first then
                return first, name
            end
        end
    end
    return first, nil
end

---The name a share is kept under: the innermost add-on, and for a library the add-on that called it, since
---a library's work is the work of whoever asked for it.
---@param first string|nil
---@param second string|nil
---@return string|nil
function WhoUtils.Key(first, second)
    if not first then
        return nil
    end
    if second and string.find(first, "^Lib") then
        return first .. "<" .. second
    end
    return first
end

---@param megabytes number
---@return string
local function Signed(megabytes)
    return string.format("%s%.1f", megabytes >= 0 and "+" or "", megabytes)
end
WhoUtils.Signed = Signed

---Names with a figure each, the largest first.
---@param by table<string, number>
---@return { name: string, value: number }[]
function WhoUtils.Ranked(by)
    local ranked = {}
    for name, value in pairs(by) do
        if type(value) == "number" then
            ranked[#ranked + 1] = { name = tostring(name), value = value }
        end
    end
    table.sort(ranked, function(a, b)
        if a.value ~= b.value then
            return a.value > b.value
        end
        return a.name < b.name
    end)
    return ranked
end

---The named shares and what the rest came to.
---@param ranked { name: string, value: number }[]
---@param min number
---@param max number
---@param fmt string How one share reads, e.g. "%s %.1f"
---@return string[] parts, number restCount, number restSum
local function Named(ranked, min, max, fmt)
    local parts, restCount, restSum = {}, 0, 0
    for _, entry in ipairs(ranked) do
        if entry.value >= min and #parts < max then
            parts[#parts + 1] = string.format(fmt, entry.name, entry.value)
        else
            restCount, restSum = restCount + 1, restSum + entry.value
        end
    end
    return parts, restCount, restSum
end

-- ------------------------------------------------------------------ the files

---What the add-ons' files took while they ran, as lines: the shares, then the largest single steps.
---@param files ErrorCatcherWhoFiles
---@param whole boolean With the figures as read; false rounds them to whole megabytes, for telling one UI load's listing from the next
---@return string[]
function WhoUtils.FilesLines(files, whole)
    local fmt = whole and "%s %.1f" or "%s %.0f"
    local parts, restCount, restSum = Named(WhoUtils.Ranked(files.by), WhoUtils.MIN_NAMED_MB, WhoUtils.MAX_NAMES, fmt)
    local head = whole
        and string.format("files: add-on pool %s MB while the files of the add-ons after this one ran (%d new globals, %d looked up on the stack)",
            Signed(files.total or 0), files.count or 0, files.traces or 0)
        or "files"
    local line = head .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "no add-on with a share to name")
    if restCount > 0 then
        line = line .. string.format(whole and "; %d more %s MB together" or "; %d more", restCount, Signed(restSum))
    end
    local lines = { line }
    local steps = {}
    for _, step in ipairs(files.steps or {}) do
        if step.mb >= WhoUtils.MIN_STEP_MB then
            if whole then
                steps[#steps + 1] = string.format("%s %s by %s", tostring(step.key), Signed(step.mb), tostring(step.by))
            else
                steps[#steps + 1] = string.format("%s by %s", tostring(step.key), tostring(step.by))
            end
        end
    end
    if #steps > 0 then
        lines[#lines + 1] = "files, the largest single steps (the pool's rise up to one new global): " .. table.concat(steps, ", ")
    end
    return lines
end

---Keep a step among the largest of the files.
---@param steps { key: string, mb: number, by: string }[]
---@param key string
---@param megabytes number
---@param by string
function WhoUtils.KeepStep(steps, key, megabytes, by)
    if megabytes < WhoUtils.MIN_STEP_MB then
        return
    end
    steps[#steps + 1] = { key = key, mb = megabytes, by = by }
    table.sort(steps, function(a, b)
        return a.mb > b.mb
    end)
    steps[WhoUtils.MAX_STEPS + 1] = nil
end

-- ------------------------------------------------------------------ the callbacks

---@return ErrorCatcherWhoSlot
function WhoUtils.Slot()
    return { n = 0, up = 0, net = 0, heap = 0, ms = 0, big = 0 }
end

---Take one call into its add-on's share.
---@param slot ErrorCatcherWhoSlot
---@param what any The event's code, or the update's name
---@param pool number The pool's change over the call, MB
---@param heap number The Lua heap's change over it, MB
---@param ms number The add-ons' time it took
function WhoUtils.Count(slot, what, pool, heap, ms)
    slot.n = slot.n + 1
    slot.net = slot.net + pool
    slot.heap = slot.heap + heap
    if pool > 0 then
        slot.up = slot.up + pool
    end
    if pool > slot.big then
        slot.big, slot.at = pool, what
    end
    -- The figure is of the frame under way: one below the reading before is a new frame, begun inside a
    -- call that waited (a coroutine), and is left out.
    if ms > 0 then
        slot.ms = slot.ms + ms
    end
end

---@param what any
---@param eventName (fun(code: number): string|nil)|nil
---@return string
local function What(what, eventName)
    if type(what) == "number" then
        return eventName and eventName(what) or ("event " .. tostring(what))
    end
    return "update " .. tostring(what)
end

---The add-ons' shares of the work of a login, as one line's words: memory first, then time.
---@param slots table<string, ErrorCatcherWhoSlot>|nil
---@param total number|nil The pool's change over the same stretch, MB
---@param eventName (fun(code: number): string|nil)|nil
---@return string|nil words nil when no call was counted
function WhoUtils.LoginWords(slots, total, eventName)
    if type(slots) ~= "table" then
        return nil
    end
    local byNet, byMs, seen, calls = {}, {}, 0, 0
    for name, slot in pairs(slots) do
        if type(slot) == "table" and type(slot.net) == "number" then
            byNet[name], byMs[name] = slot.net, slot.ms or 0
            seen, calls = seen + slot.net, calls + (slot.n or 0)
        end
    end
    if calls == 0 then
        return nil
    end
    local parts, restCount, restSum = {}, 0, 0
    for _, entry in ipairs(WhoUtils.Ranked(byNet)) do
        local slot = slots[entry.name]
        if entry.value >= WhoUtils.MIN_NAMED_MB and #parts < WhoUtils.MAX_NAMES then
            local part = string.format("%s %s (Lua heap %s, %d ms, %d call%s", entry.name, Signed(entry.value), Signed(slot.heap or 0),
                math.floor((slot.ms or 0) + 0.5), slot.n or 0, slot.n == 1 and "" or "s")
            if (slot.big or 0) >= WhoUtils.MIN_NAMED_MB and (slot.n or 0) > 1 then
                part = part .. string.format(", %s in one at %s", Signed(slot.big), What(slot.at, eventName))
            elseif (slot.n or 0) == 1 then
                part = part .. ", at " .. What(slot.at, eventName)
            end
            parts[#parts + 1] = part .. ")"
        else
            restCount, restSum = restCount + 1, restSum + entry.value
        end
    end
    local words = string.format("%s MB inside the callbacks of add-ons", Signed(seen))
    if type(total) == "number" then
        words = string.format("add-on pool %s MB, %s; outside them %s", Signed(total), words, Signed(total - seen))
    end
    words = words .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "none with a share to name")
    if restCount > 0 then
        words = words .. string.format("; %d more %s together", restCount, Signed(restSum))
    end
    local times = Named(WhoUtils.Ranked(byMs), WhoUtils.MIN_NAMED_MS, WhoUtils.MAX_TIMES, "%s %.0f ms")
    if #times > 0 then
        words = words .. "; most add-on time: " .. table.concat(times, ", ")
    end
    return words
end

---The shares a record kept, for the UI load after to word: a UI load the game ended seconds in leaves these.
---@param record ErrorCatcherSessionRecord
---@param eventName (fun(code: number): string|nil)|nil
---@return string|nil
function WhoUtils.RecordLine(record, eventName)
    local total = type(record.used) == "number" and type(record.whoBase) == "number" and (record.used - record.whoBase) or nil
    local words = WhoUtils.LoginWords(record.who, total, eventName)
    if not words then
        return nil
    end
    return "its work by add-on, from this add-on's load event to that save: " .. words
end

---What the game's low memory warning found, as a record keeps it.
---@param warn any
---@return string|nil
function WhoUtils.WarnWords(warn)
    if type(warn) ~= "table" or type(warn.mb) ~= "number" then
        return nil
    end
    local words = string.format("the game's warning said %d MB %d s in, the pool read %s then", warn.mb, warn.age or 0,
        type(warn.read) == "number" and string.format("%.1f", warn.read) or "?")
    if warn.during then
        words = words .. ", inside a callback of " .. tostring(warn.during)
    elseif warn.last then
        words = words .. ", between callbacks, the last one of " .. tostring(warn.last)
    end
    if type(warn.after) == "number" and type(warn.read) == "number" then
        words = words .. string.format("; a collection then took it to %.1f", warn.after)
    end
    return words
end

---The collections run while a login lasted, as words; nil for none.
---@param eased any
---@return string|nil
function WhoUtils.EasedWords(eased)
    if type(eased) ~= "table" or #eased == 0 then
        return nil
    end
    local parts = {}
    for _, one in ipairs(eased) do
        if type(one) == "table" and type(one.from) == "number" and type(one.to) == "number" then
            parts[#parts + 1] = string.format("%s s in %.1f -> %.1f", tostring(one.age or "?"), one.from, one.to)
        end
    end
    if #parts == 0 then
        return nil
    end
    return "collections run in it (add-on pool, MB): " .. table.concat(parts, ", ")
end

-- ------------------------------------------------------------------ forced UI reloads on record

---What is kept of a UI load the game ended by a reload nobody asked for. Short strings only: a saved string
---of 2000 bytes fails the whole save on a console.
---@param record ErrorCatcherSessionRecord
---@param number number
---@param eventName (fun(code: number): string|nil)|nil
---@return table
function WhoUtils.ForcedEntry(record, number, eventName)
    local total = type(record.used) == "number" and type(record.whoBase) == "number" and (record.used - record.whoBase) or nil
    local work = WhoUtils.LoginWords(record.who, total, eventName)
    return {
        number = number,
        load = record.loadNumber,
        wall = record.wall,
        character = record.character,
        zone = record.zone,
        age = record.age,
        used = record.used,
        high = record.high,
        heap = record.heap,
        warn = WhoUtils.WarnWords(record.warn),
        eased = WhoUtils.EasedWords(record.eased),
        work = work and string.sub(work, 1, 400) or nil,
    }
end

---@param entry table
---@param wallClock fun(stamp: number): string
---@return string
function WhoUtils.ForcedLine(entry, wallClock)
    local line = string.format("forced UI reload #%s on record: %s, %s in %s, %s s into UI load #%s; add-on pool read %s MB (highest %s), Lua heap %s",
        tostring(entry.number or "?"), type(entry.wall) == "number" and wallClock(entry.wall) or "?", tostring(entry.character or "?"),
        tostring(entry.zone or "?"), tostring(entry.age or "?"), tostring(entry.load or "?"),
        type(entry.used) == "number" and string.format("%.1f", entry.used) or "?",
        type(entry.high) == "number" and string.format("%.1f", entry.high) or "?",
        type(entry.heap) == "number" and string.format("%.1f", entry.heap) or "?")
    if entry.warn then
        line = line .. "; " .. tostring(entry.warn)
    end
    if entry.eased then
        line = line .. "; " .. tostring(entry.eased)
    end
    if entry.work then
        line = line .. "; work by add-on: " .. tostring(entry.work)
    end
    return line
end

ErrorCatcher.WhoUtils = WhoUtils
