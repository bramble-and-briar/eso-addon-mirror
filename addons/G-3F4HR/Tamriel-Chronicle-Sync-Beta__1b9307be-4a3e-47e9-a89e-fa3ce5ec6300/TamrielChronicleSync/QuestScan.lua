-- Tamriel Chronicle Sync. The only shared namespace is created in Catalog.lua.
local T = TamrielChronicleSync
T.name = "TamrielChronicleSync"
T.version = "0.3.0"
T.examples = { 4296, 1799, 4887, 4257, 3436, 4998 }
T.byId = {}
for _, id in ipairs(T.catalog) do T.byId[id] = true end

-- Only public query functions are used. A missing result is NOT false.
local function query(fn, ...)
    if type(fn) ~= "function" then return false end
    if type(pcall) == "function" then return pcall(fn, ...) end
    return true, fn(...)
end

local function ask(fn, id)
    local ok, value = query(fn, id)
    if ok and type(value) == "boolean" then return value end
    return nil
end

function T.Title(id)
    local ok, name = query(GetQuestName, id)
    if not ok or type(name) ~= "string" or name == "" then
        return "Quest " .. id
    end
    -- Do not let game formatting escape into a row or the local chat.
    name = name:gsub("%^.*$", ""):gsub("[|%c]", " ")
    return name
end

function T.InJournal(id)
    return ask(HasQuest, id)
end

-- Iterator first, then one independent query per ID in the catalog.
-- A watchdog and duplicate guard bound the work even for a broken iterator.
local MAX_HISTORY = 20000
local function readNext(s)
    local ok, id
    if s.last then
        ok, id = query(s.nextId, s.last)
    else
        ok, id = query(s.nextId)
    end
    if not ok then
        s.problem = "Lesefehler"
    elseif id == nil then
        s.complete = true
    elseif type(id) ~= "number" or id <= 0 or id ~= math.floor(id) or
           s.history[id] or s.count >= MAX_HISTORY then
        s.problem = "Liste abgebrochen"
    else
        s.history[id] = true
        s.last = id
        s.count = s.count + 1
        if not T.byId[id] then s.other = s.other + 1 end
        return
    end
    s.reading = false
end

local function check(s, id)
    local direct = ask(s.hasDone, id)
    local listed = s.history[id]
    if listed == nil and s.complete then listed = false end
    s.direct[id] = direct
    if direct == nil then s.errors = s.errors + 1 end
    if direct then s.positive = s.positive + 1 end
    local status
    if listed == nil or direct == nil then
        status = "unknown"
    elseif direct ~= listed then
        status = "conflict"
    elseif direct then
        status = "confirmed"
    else
        status = "absent"
    end
    s.status[id] = status
    if status == "confirmed" then
        s.confirmed[#s.confirmed + 1] = id
    elseif status == "conflict" or status == "unknown" then
        s.review[#s.review + 1] = id
    end
end

function T.NewScan()
    local s = {
        hasDone = HasCompletedQuest, nextId = GetNextCompletedQuestId,
        checked = 0, count = 0, other = 0, positive = 0, errors = 0,
        reading = true, complete = false, done = false,
        confirmed = {}, review = {}, status = {}, history = {}, direct = {},
    }
    if type(s.nextId) ~= "function" then
        s.reading = false
        s.problem = "Liste fehlt"
    end
    return s
end

function T.Step(s, budget)
    for n = 1, budget do
        if s.reading then
            readNext(s)
        elseif s.checked < #T.catalog then
            s.checked = s.checked + 1
            check(s, T.catalog[s.checked])
            if s.checked == #T.catalog then
                s.done = true
                return true
            end
        else
            return true
        end
    end
    return false
end

function T.Row(s, id)
    local code = s.status[id]
    local first = s.direct[id]
    local second = s.history[id]
    if second == nil and s.complete then second = false end
    local task = T.InJournal(id)
    local label
    if code == "confirmed" then
        label = task and "Erledigt + aktiv" or "Erledigt"
    elseif code == "conflict" then
        label = "Abweichung"
    elseif code == "unknown" then
        label = "Unklar"
    elseif task then
        label = "Im Tagebuch"
    else
        label = "Kein Nachweis"
    end
    local function flag(x)
        if x == nil then return "?" end
        return x and "Ja" or "Nein"
    end
    return { id = id, title = T.Title(id), direct = flag(first), list = flag(second),
             label = label, code = code, active = task }
end

function T.Select(text)
    local ids, used = {}, {}
    for arg in text:gmatch("%S+") do
        local id = arg:match("^%d+$") and tonumber(arg)
        if not id or not T.byId[id] then
            return nil, "Bitte nur reguläre Quest-IDs der Chronik eingeben. Beispiel /tcsync 1799"
        end
        if not used[id] then
            used[id] = true
            ids[#ids + 1] = id
        end
        if #ids > 6 then return nil, "Bitte höchstens sechs verschiedene IDs eingeben." end
    end
    return #ids == 0 and T.examples or ids
end
