-- GuildSalesLedgerMemoryActions.lua: where the add-on pool goes, for the log (gsl-mem, 2026-12-08).
--
-- James, 2026-12-08: "I'm also curious if you can explain to me where the memory is going: how do we have that many
-- megabytes? I know we're storing tons of data, but which data exactly is taking up so much space? I don't know if
-- it's possible for you to determine that with logs" and "I don't understand how it's possible that the add-on can
-- just keep growing in size like that, and how every view requires more and more megabytes." His log of 0.55.0 gave
-- the pool at load (33 MB) and 13 minutes on (61), a job's line for each job, and nothing between: 8 MB arrived in
-- 20 s on the HUD with no job on record (console.log L31122-31126). Three things are written here, each from numbers
-- already read, none of them a setting or a command:
-- * the code line, once at load: what the add-on's files took of the pool as they ran, the heaviest by name
--   (GSL.FileRan, the root file);
-- * the census, once after arrival: the saved data as it stands in memory, by part, estimated from its strings and
--   tables (this add-on's by the saved table's keys; other add-ons' saved tables this one knows the names of, each as
--   one figure);
-- * the trace, all session: one line whenever the pool stands TRACE_STEP_MB over the last line's figure, or has come
--   back TRACE_BACK_MB from its lowest since, saying what the pool and the heap did over the stretch, how much of it
--   came while this add-on's own code ran, by the door it was entered through (the root file's meter), and how much
--   came outside it. Looked at once a second by an update of its own, which makes nothing where it writes nothing.
local GSL = GuildSalesLedger

local Memory = {}

local TRACE_NAME = GSL.name .. "_MemoryTrace"
local TRACE_MS = 1000
local TRACE_STEP_MB = 1         -- a line where the pool stands this far over the last line's figure
local TRACE_BACK_MB = 3         -- or this far over its lowest since that line, having fallen
local TRACE_LABELS = 6          -- doors named on a trace line, the largest first
local SESSION_LABELS = 14       -- and on the line as the UI goes
local CENSUS_AFTER_MS = 25000   -- after the arrival: the add-ons' own work on entering the world is over by then
local CENSUS_DEPTH = 12
local CODE_FILES = 10           -- files named on the code line

-- The saved tables of other add-ons this one knows the name of (the owner's own and the ones his logs name): each is
-- counted as one figure where it is there. An add-on not listed is not seen: there is no list of saved tables to ask.
local OTHER_SAVED = { "LibConsoleLoggerSavedVars", "ErrorCatcherSavedVars", "JumpToSearchSavedVars", "SmartTraderSavedVars", "PreviewAnywhereSavedVars",
    "BetterCharacterOverviewSavedVariables", "DevSandbox3SavedVars", "TravelWheelSavedVars", "GuildNameTickerSavedVars", "SnipersFriendSavedVars",
    "SatchelExchangeSavedVars", "AlchemySurveyRerollerSavedVars", "FurnishingCatalogSavedVars", "VaultCategoriesSavedVars", "ShoppingListSavedVars",
    "ChatLogPreserverSavedVars", "CooldownTrackerSavedVars", "CyrodiilAlertsSavedVars", "EndeavorTrackerSavedVars", "ExtraToolbeltSavedVars",
    "RideAlongSavedVars", "GreenBarIntelSavedVars", "EnemyInspectorSavedVars", "FurnitureFinderLiteSavedVars", "SrendarrDB", "LibHarvensAddonSettingsSavedVars" }

-- The stretch since the trace's last line, and the UI load's figures (the meter's stretches, folded at every line).
local trace = { pool = nil, heap = 0, ms = 0, low = nil, lines = 0, loadPool = nil, loadHeap = 0, loadMs = 0 }
local session = { pool = {}, heap = {}, ms = {}, calls = {} }

---A figure for "%+.2f" that is never written "-0.00": what rounds to nothing is nothing.
local function Signed(value)
    return math.abs(value) < 0.005 and 0 or value
end

local function SceneName()
    local scene = SCENE_MANAGER and SCENE_MANAGER.GetCurrentScene and SCENE_MANAGER:GetCurrentScene()
    return scene and scene.GetName and scene:GetName() or "no scene"
end

---The doors of one set of figures as text: those that moved the pool, the largest change first, then the ones that
---took the most time (a door that moved nothing is the add-on's code running all the same).
---@param from table { pool, heap, ms, calls } by label
---@param most integer doors named by the pool
---@return string text
---@return number pool, number heap, number ms, integer calls the sums over every door
local DOORS_BY_TIME = 4
local function DoorsText(from, most)
    local names, pool, heap, ms, calls = {}, 0, 0, 0, 0
    for label, n in pairs(from.calls) do
        if n > 0 then
            names[#names + 1] = label
            pool, heap, ms, calls = pool + from.pool[label], heap + from.heap[label], ms + from.ms[label], calls + n
        end
    end
    table.sort(names, function(a, b)
        local pa, pb = math.abs(from.pool[a]), math.abs(from.pool[b])
        if pa ~= pb then
            return pa > pb
        end
        return a < b
    end)
    local parts, said, restPool, rest = {}, {}, 0, 0
    for index, label in ipairs(names) do
        if index <= most and math.abs(from.pool[label]) >= 0.005 then
            parts[#parts + 1] = string.format("%s %+.2f (heap %+.1f, %d call(s), %d ms)", label, from.pool[label], from.heap[label], from.calls[label], from.ms[label])
            said[label] = true
        else
            restPool, rest = restPool + from.pool[label], rest + 1
        end
    end
    if rest > 0 then
        parts[#parts + 1] = string.format("%d other door(s) %+.2f together", rest, Signed(restPool))
    end
    table.sort(names, function(a, b)
        if from.ms[a] ~= from.ms[b] then
            return from.ms[a] > from.ms[b]
        end
        return a < b
    end)
    local slow = {}
    for index = 1, math.min(#names, DOORS_BY_TIME) do
        local label = names[index]
        if from.ms[label] > 0 then
            slow[#slow + 1] = string.format("%s %d ms in %d call(s)", label, from.ms[label], from.calls[label])
        end
    end
    if #slow > 0 then
        parts[#parts + 1] = "the most time: " .. table.concat(slow, ", ")
    end
    return #parts > 0 and table.concat(parts, ", ") or "none entered", pool, heap, ms, calls
end

---The meter's stretch folded into the UI load's figures and emptied; its text and sums are returned first.
local function Fold()
    local meter = GSL.meter
    local text, pool, heap, ms, calls = DoorsText(meter, TRACE_LABELS)
    for label, n in pairs(meter.calls) do
        if n > 0 then
            session.pool[label] = (session.pool[label] or 0) + meter.pool[label]
            session.heap[label] = (session.heap[label] or 0) + meter.heap[label]
            session.ms[label] = (session.ms[label] or 0) + meter.ms[label]
            session.calls[label] = (session.calls[label] or 0) + n
            -- (emptied in place: a key that is there is set, none is added or taken while the table is walked)
            meter.pool[label], meter.heap[label], meter.ms[label], meter.calls[label] = 0, 0, 0, 0
        end
    end
    return text, pool, heap, ms, calls
end

---One line of the trace: the stretch since the last, and a new stretch begun.
---@param prefix string
---@param pool number the add-on pool now, MB
function Memory.Line(prefix, pool)
    local heap, now = GSL.HeapMb(), GetGameTimeMilliseconds()
    local text, inPool, inHeap, inMs, inCalls = Fold()
    local rose, heapRose = pool - trace.pool, heap - trace.heap
    trace.lines = trace.lines + 1
    GSL.Log("%s: the add-on pool %.2f -> %.2f MB (%+.2f) in %d s, %.2f at its lowest between; the Lua heap %.1f -> %.1f MB (%+.1f); scene %s; inside this add-on's own code %+.2f MB (heap %+.1f) over %d call(s) of %d ms: %s; outside it %+.2f MB (heap %+.1f): the game, other add-ons, and what of this add-on runs outside its counted doors",
        prefix, trace.pool, pool, rose, math.floor((now - trace.ms) / 1000 + 0.5), trace.low or pool, trace.heap, heap, heapRose, SceneName(),
        Signed(inPool), inHeap, inCalls, inMs, text, Signed(rose - inPool), heapRose - inHeap)
    trace.pool, trace.heap, trace.ms, trace.low = pool, heap, now, pool
end

---The once-a-second look: numbers read and compared; a line only where the pool rose.
local function Look()
    local pool = GSL.PoolMb()
    if not (pool and trace.pool) then
        return
    end
    if pool < trace.low then
        trace.low = pool
    end
    if pool - trace.pool >= TRACE_STEP_MB then
        Memory.Line("memory trace", pool)
    elseif pool - trace.low >= TRACE_BACK_MB then
        Memory.Line("memory trace (back up from its lowest)", pool)
    end
end
Memory.LookForTests = Look

-- ---------------------------------------------------------------- the code line

---What the add-on's files took as they ran, written once; the marks are let go.
local function CodeLine()
    local marks = GSL.fileMarks
    GSL.fileMarks = nil
    if not (marks and marks.first and #marks.names > 0) then
        return
    end
    local files, lastPool, lastHeap = {}, marks.first, marks.firstHeap
    for index, name in ipairs(marks.names) do
        files[index] = { name = name, pool = marks.pool[index] - lastPool }
        lastPool, lastHeap = marks.pool[index], marks.heap[index]
    end
    table.sort(files, function(a, b)
        if a.pool ~= b.pool then
            return a.pool > b.pool
        end
        return a.name < b.name
    end)
    local parts, rest = {}, 0
    for index, file in ipairs(files) do
        if index <= CODE_FILES then
            parts[index] = string.format("%s %+.2f", file.name, file.pool)
        else
            rest = rest + file.pool
        end
    end
    GSL.Log("code: this add-on's %d file(s) took the add-on pool from %.2f to %.2f MB as they ran (%+.2f; the Lua heap %+.1f; a file's figure is its functions, what it makes as it runs and what loading it left behind): %s; the other %d together %+.2f; from its last file to its load event (the files of the add-ons after it, and every add-on's saved data read) %s",
        #files, marks.first, lastPool, lastPool - marks.first, lastHeap - (marks.firstHeap or lastHeap), table.concat(parts, ", "), math.max(0, #files - CODE_FILES), rest,
        trace.loadPool and string.format("%+.2f, to %.2f MB", trace.loadPool - lastPool, trace.loadPool) or "not read")
end

-- ---------------------------------------------------------------- the census

local function Pow2(n)
    local size = 0
    if n > 0 then
        size = 1
        while size < n do
            size = size * 2
        end
    end
    return size
end

---Count a saved value into `acc`: its strings and their text, its tables and what their slots take. A table is
---counted once (`acc.seen`: another add-on's saved table may hold one twice, or itself), and a part of more than
---CENSUS_VALUES values is cut there and said so, since a part is counted whole inside one step of the job.
local CENSUS_VALUES = 60000
local function Count(value, acc, depth)
    local kind = type(value)
    if kind == "string" then
        acc.strings, acc.text = acc.strings + 1, acc.text + #value
    elseif kind == "table" and depth <= CENSUS_DEPTH and not acc.seen[value] and acc.left > 0 then
        acc.seen[value] = true
        -- (Its whole-number keys are an array's slots where they run 1 to their count with none missing; no `#`, which
        -- says nothing sure of a table with a gap.)
        local whole, highest, keyed = 0, 0, 0
        for key, inner in pairs(value) do
            if type(key) == "number" and key >= 1 and key % 1 == 0 then
                whole = whole + 1
                if key > highest then
                    highest = key
                end
            else
                keyed = keyed + 1
                if type(key) == "string" then
                    acc.strings, acc.text = acc.strings + 1, acc.text + #key
                end
            end
            acc.left = acc.left - 1
            if acc.left <= 0 then
                acc.cut = true
                break
            end
            Count(inner, acc, depth + 1)
        end
        local array = 0
        if highest == whole then
            array = whole
        else
            keyed = keyed + whole
        end
        acc.tables, acc.entries = acc.tables + 1, acc.entries + array + keyed
        acc.slots = acc.slots + Pow2(array) * 16 + Pow2(keyed) * 40
    end
end

local function EstimateMb(acc)
    return (acc.strings * 24 + acc.text + acc.tables * 56 + acc.slots) / (1024 * 1024)
end

---This add-on's saved table as the game holds it: the table holding `worlds`, found from the global named by
---GSL.savedVarsName (Default, then the account, then "$AccountWide") with rawget and pairs. GSL.state.savedVars is
---the game's interface to it, whose own keys are its functions, so it is never walked.
local SAVED_DEPTH = 4
local function SavedTable(value, depth)
    if type(value) ~= "table" then
        return nil
    end
    if type(rawget(value, "worlds")) == "table" then
        return value
    end
    if depth >= SAVED_DEPTH then
        return nil
    end
    for _, inner in pairs(value) do
        local found = SavedTable(inner, depth + 1)
        if found then
            return found
        end
    end
    return nil
end

---The parts to count: this add-on's saved table by its keys (a world's by the world's keys), then the other add-ons'
---saved tables there are.
local function CensusParts()
    local parts = {}
    local root = rawget(_G, GSL.savedVarsName)
    local saved = nil
    if type(root) == "table" then
        -- (the current account's path first; any other table holding `worlds` within reach after it)
        local default = rawget(root, "Default")
        local account = type(default) == "table" and type(GetDisplayName) == "function" and rawget(default, GetDisplayName())
        saved = SavedTable(type(account) == "table" and rawget(account, "$AccountWide"), SAVED_DEPTH) or SavedTable(root, 0)
    end
    if not saved then
        GSL.Log("saved data in memory: this add-on's saved table was not found: no table holding its worlds within %d levels of the global %s (%s)", SAVED_DEPTH, GSL.savedVarsName, type(root))
    else
        for key, value in pairs(saved) do
            if key == "worlds" and type(value) == "table" then
                local worlds = 0
                for _ in pairs(value) do
                    worlds = worlds + 1
                end
                for world, data in pairs(value) do
                    if type(data) == "table" then
                        for inner, innerValue in pairs(data) do
                            parts[#parts + 1] = { name = worlds > 1 and (tostring(inner) .. "@" .. tostring(world)) or tostring(inner), value = innerValue }
                        end
                    end
                end
            else
                parts[#parts + 1] = { name = tostring(key), value = value }
            end
        end
    end
    for _, name in ipairs(OTHER_SAVED) do
        local other = rawget(_G, name)
        if type(other) == "table" and name ~= GSL.savedVarsName then
            parts[#parts + 1] = { name = name, value = other, other = true }
        end
    end
    return parts
end

local function CensusText(list, most)
    table.sort(list, function(a, b)
        if a.mb ~= b.mb then
            return a.mb > b.mb
        end
        return a.name < b.name
    end)
    local parts, total, rest = {}, 0, 0
    for index, part in ipairs(list) do
        total = total + part.mb
        if index <= most then
            parts[index] = string.format("%s %.2f (%d string(s) of %.2f MB of text, %d table(s) of %d entries%s)", part.name, part.mb, part.strings, part.text / (1024 * 1024), part.tables, part.entries,
                part.cut and ", CUT SHORT at its first " .. CENSUS_VALUES .. " values" or "")
        else
            rest = rest + part.mb
        end
    end
    if #list > most then
        parts[#parts + 1] = string.format("%d more %.2f together", #list - most, rest)
    end
    return total, #parts > 0 and table.concat(parts, ", ") or "none"
end

---The census as a job on the queue: a part a step, each counted whole inside its step (a table is never left half
---walked across frames, where a sale or a scan could change it under the walk).
local function CensusJob()
    local job = { label = "the saved data's census", at = 0, own = {}, others = {}, startedAt = GetGameTimeMilliseconds(), workMs = 0, steps = 0, longestMs = 0 }
    function job.Step(self, deadlineMs)
        if not self.parts then
            self.parts = CensusParts()
            return #self.parts == 0
        end
        repeat
            self.at = self.at + 1
            local part = self.parts[self.at]
            if not part then
                return true
            end
            local startedMs = GetGameTimeMilliseconds()
            local acc = { strings = 0, text = 0, tables = 0, entries = 0, slots = 0, seen = {}, left = CENSUS_VALUES }
            Count(part.value, acc, 1)
            acc.name, acc.mb, acc.seen = part.name, EstimateMb(acc), nil
            local list = part.other and self.others or self.own
            list[#list + 1] = acc
            part.value = nil
            local tookMs = GetGameTimeMilliseconds() - startedMs
            self.workMs, self.steps, self.longestMs = self.workMs + tookMs, self.steps + 1, math.max(self.longestMs, tookMs)
        until GetGameTimeMilliseconds() >= deadlineMs
        return self.at >= #self.parts
    end
    function job.Done(self, failed)
        if failed then
            GSL.Log("saved data in memory: the census did not end (%s)", tostring(self.error or "dropped"))
            return
        end
        -- (Two lines, each well under the 1,800 bytes a saved string may have: the log's lines are saved too.)
        local ownMb, ownText = CensusText(self.own, 10)
        local otherMb, otherText = CensusText(self.others, 8)
        GSL.Log("saved data in memory, estimated from counts (a string 24 B and its text, a table 56 B, 16 B an array slot, 40 B a keyed one): this add-on's about %.2f MB: %s",
            ownMb, ownText)
        GSL.Log("saved data in memory: other add-ons' saved tables seen, about %.2f MB: %s; counted in %d ms of work over %d part(s), the longest %d ms; %s",
            otherMb, otherText, self.workMs, self.steps, self.longestMs, GSL.MemText())
    end
    return job
end
Memory.CensusJobForTests = CensusJob

-- ---------------------------------------------------------------- the code probe

-- What code costs by its form: one sample function compiled PROBE_COPIES times from one of three texts (A as written
-- over 40 lines, B the same joined on one line, C as A with every local, parameter and upvalue name cut to one or two
-- letters), each copy kept, and the pool and the heap read around it with two collections on either side. One form a
-- UI load, so each begins from the same state and holds a third of the code: `codeProbeForm` in the saved table is
-- the last form read, and after the third no probe runs.
local PROBE_AFTER_MS = 40000    -- after the arrival, and after the census's 25 s
local PROBE_COPIES = 400
local PROBE_PER_STEP = 40       -- compiles a step at most, the step's deadline first
local PROBE_TAIL = 7            -- a copy's comment: "--" and its number in five digits
local PROBE_A = [[
return function(sourceText, weightPerLetter)
    local runningChecksum = 0
    local letterCount = 0
    local highestByteSeen = 0
    local countsByLetter = {}
    local separatorByte = string.byte(",")
    local fieldStartIndex = 1
    local collectedFields = {}
    local function rememberField(fieldEndIndex)
        local fieldText = string.sub(sourceText, fieldStartIndex, fieldEndIndex)
        collectedFields[#collectedFields + 1] = fieldText
        fieldStartIndex = fieldEndIndex + 2
        return #fieldText
    end
    for characterIndex = 1, #sourceText do
        local currentByte = string.byte(sourceText, characterIndex)
        if currentByte == separatorByte then
            rememberField(characterIndex - 1)
        else
            letterCount = letterCount + 1
            runningChecksum = (runningChecksum * 31 + currentByte * weightPerLetter) % 2147483647
            if currentByte > highestByteSeen then
                highestByteSeen = currentByte
            end
            countsByLetter[currentByte] = (countsByLetter[currentByte] or 0) + 1
        end
    end
    local lastFieldLength = rememberField(#sourceText)
    local summaryOfText = {
        checksum = runningChecksum,
        letters = letterCount,
        highest = highestByteSeen,
        fields = collectedFields,
        last = lastFieldLength,
        label = "summary of the text",
        unit = "bytes",
    }
    return summaryOfText, countsByLetter
end
]]
local PROBE_C = [[
return function(s, w)
    local c = 0
    local n = 0
    local h = 0
    local t = {}
    local sb = string.byte(",")
    local fs = 1
    local f = {}
    local function rf(e)
        local x = string.sub(s, fs, e)
        f[#f + 1] = x
        fs = e + 2
        return #x
    end
    for i = 1, #s do
        local b = string.byte(s, i)
        if b == sb then
            rf(i - 1)
        else
            n = n + 1
            c = (c * 31 + b * w) % 2147483647
            if b > h then
                h = b
            end
            t[b] = (t[b] or 0) + 1
        end
    end
    local l = rf(#s)
    local r = {
        checksum = c,
        letters = n,
        highest = h,
        fields = f,
        last = l,
        label = "summary of the text",
        unit = "bytes",
    }
    return r, t
end
]]

local PROBE_FORMS = {
    { letter = "A", says = "40 lines as written" },
    { letter = "B", says = "the same on one line" },
    { letter = "C", says = "40 lines with short local names" },
}

local function ProbeText(form)
    if form == 1 then
        return PROBE_A
    elseif form == 2 then
        -- (the sample holds no line comment, so its lines join with a space)
        return (string.gsub(PROBE_A, "\n%s*", " "))
    end
    return PROBE_C
end

---The form the next probe reads: one past the last form the saved table names; nil once the third is read.
local function ProbeFormDue()
    local saved = GSL.state and GSL.state.savedVars
    local last = type(saved) == "table" and tonumber(saved.codeProbeForm) or 0
    if last < #PROBE_FORMS then
        return last + 1
    end
    return nil
end

local function ProbeRead(form)
    local saved = GSL.state and GSL.state.savedVars
    if type(saved) == "table" then
        saved.codeProbeForm = form
    end
end

local function CodeProbeJob(form)
    local job = { label = "the code probe", form = form, phase = "before", copies = nil, figure = {} }
    function job.Step(self, deadlineMs)
        if not self.text then
            local compile = rawget(_G, "LoadString") or rawget(_G, "zo_loadstring")
            if type(compile) ~= "function" then
                self.failed = "no LoadString or zo_loadstring function: " .. type(compile)
                return true
            end
            self.compile, self.text = compile, ProbeText(self.form)
            return false
        end
        local figure = self.figure
        if self.phase == "before" then
            GSL.Query.Collect(2)
            figure.pool, figure.heap, self.phase, self.copies = GSL.PoolMb(), GSL.HeapMb(), "compile", {}
            return false
        end
        if self.phase == "after" then
            -- (the copies still held: what is read is the code standing in memory)
            GSL.Query.Collect(2)
            local pool = GSL.PoolMb()
            figure.pool = pool and figure.pool and pool - figure.pool or nil
            figure.heap = GSL.HeapMb() - figure.heap
            return true
        end
        local copies, text = self.copies, self.text
        for _ = 1, PROBE_PER_STEP do
            -- (each copy's text unique and of one length: a comment holding its number in five digits)
            local ok, fn, err = pcall(self.compile, text .. string.format("--%05d", #copies + 1))
            if not ok or type(fn) ~= "function" then
                self.failed = string.format("form %s, copy %d: %s", PROBE_FORMS[self.form].letter, #copies + 1, tostring(ok and err or fn))
                return true
            end
            copies[#copies + 1] = fn
            if #copies >= PROBE_COPIES then
                self.phase = "after"
                return false
            end
            if GetGameTimeMilliseconds() >= deadlineMs then
                break
            end
        end
        return false
    end
    function job.Done(self, failed)
        local figure, text = self.figure, self.text
        self.copies, self.text, self.compile = nil, nil, nil
        if failed then
            -- (not marked as read: the same form is due at the next UI load)
            GSL.Log("code probe: it did not end (%s)", tostring(self.error or "dropped"))
            return
        end
        if self.failed then
            GSL.Log("code probe: LoadString is not callable here (%s)", self.failed)
            ProbeRead(#PROBE_FORMS)
            return
        end
        GSL.Query.Collect(2)
        local function Mb(value)
            return value and string.format("%+.2f", Signed(value)) or "not read"
        end
        local kind = PROBE_FORMS[self.form]
        GSL.Log("code probe: form %s of %d, %d copies of one function, %s: the add-on pool %s MB, the heap %s MB; a copy's text %d bytes; LoadString was callable",
            kind.letter, #PROBE_FORMS, PROBE_COPIES, kind.says, Mb(figure.pool), Mb(figure.heap), #text + PROBE_TAIL)
        ProbeRead(self.form)
    end
    return job
end
Memory.CodeProbeJobForTests = CodeProbeJob
Memory.CodeProbeFormDueForTests = ProbeFormDue

-- ---------------------------------------------------------------- the doors

---As the UI goes: the trace's last stretch, then the UI load by door.
function Memory.UiGoes()
    local pool = GSL.PoolMb()
    if not (pool and trace.pool) then
        return
    end
    Memory.Line("memory trace as the UI goes", pool)
    local text, inPool, inHeap, inMs, inCalls = DoorsText(session, SESSION_LABELS)
    local stepped = GSL.Query and GSL.Query.SteppedText and GSL.Query.SteppedText()
    GSL.Log("memory by door this UI load: since its load event the add-on pool %.2f -> %.2f MB (%+.2f) in %d s over %d trace line(s), the Lua heap %.1f -> %.1f MB; inside this add-on's own code %+.2f MB (heap %+.1f) over %d call(s) of %.1f s: %s; outside it %+.2f MB (heap %+.1f)%s",
        trace.loadPool, pool, pool - trace.loadPool, math.floor((GetGameTimeMilliseconds() - trace.loadMs) / 1000 + 0.5), trace.lines, trace.loadHeap, GSL.HeapMb(),
        Signed(inPool), inHeap, inCalls, inMs / 1000, text, Signed(pool - trace.loadPool - inPool), GSL.HeapMb() - trace.loadHeap - inHeap, stepped and ("; " .. stepped) or "")
end

---At the add-on's load event, inside its door: the trace begins where that door was entered, so what the add-on's
---own start makes is inside the first stretch on both sides of the sum.
function Memory.Initialize()
    local meter = GSL.meter
    local pool = (meter.depth > 0 and meter.atPool) or GSL.PoolMb()
    if not pool then
        GSL.Log("memory trace: this client gives no add-on pool figure: no trace, no code line")
        GSL.fileMarks = nil
        return
    end
    local heap, now = meter.depth > 0 and meter.atHeap or GSL.HeapMb(), meter.depth > 0 and meter.atMs or GetGameTimeMilliseconds()
    trace.pool, trace.heap, trace.ms, trace.low = pool, heap, now, pool
    trace.loadPool, trace.loadHeap, trace.loadMs = pool, heap, now
    CodeLine()
    EVENT_MANAGER:RegisterForUpdate(TRACE_NAME, TRACE_MS, GSL.Guard("MemoryTrace", Look))
    if rawget(_G, "EVENT_PLAYER_ACTIVATED") and type(rawget(_G, "zo_callLater")) == "function" then
        local name = GSL.name .. "_MemoryCensus"
        EVENT_MANAGER:RegisterForEvent(name, EVENT_PLAYER_ACTIVATED, GSL.Guard("MemoryArrived", function()
            EVENT_MANAGER:UnregisterForEvent(name, EVENT_PLAYER_ACTIVATED)
            zo_callLater(GSL.Guard("MemoryCensus", function()
                GSL.Query.Enqueue(CensusJob())
            end), CENSUS_AFTER_MS)
            local form = ProbeFormDue()
            if form then
                zo_callLater(GSL.Guard("MemoryCodeProbe", function()
                    GSL.Query.Enqueue(CodeProbeJob(form))
                end), PROBE_AFTER_MS)
            end
        end))
    end
end

GSL.Memory = Memory

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("MemoryActions")
end
