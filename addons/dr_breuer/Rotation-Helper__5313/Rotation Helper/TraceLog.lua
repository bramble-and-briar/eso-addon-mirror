-- 0.11.109: the traces of the last fights are saved as compact text.
--
-- Each trace row used to be saved as a table of its own: about 2.5 MB per
-- character in the SavedVariables file. The game reads that whole file into
-- memory whenever the interface loads, for every character of the account.
-- As text the same rows take about a tenth, and a handful of strings instead
-- of tens of thousands of tables.
--
-- One row is "time;event;field..." where a field is its name, one sign and
-- its value: "=" text, "#" number, "+" true, "-" false. Rows are joined with
-- "|" into pieces short enough for a saved string (the game cuts long ones).
-- Nothing here is read back by the addon; it is for looking at a fight later.
local RH = RotationHelper
local Log = {}
RH.TraceLog = Log

Log.FORMAT = 2
local PIECE = 1800
-- Rows encoded per step after a fight, so that its end causes no hitch.
local STEP_ROWS, STEP_NAME = 80, "RotationHelperTraceLog"

local function Number(value)
    if value % 1 == 0 then return string.format("%.0f", value) end
    return (string.format("%.3f", value):gsub("0+$", ""))
end

local function Text(value)
    return (tostring(value):gsub("[;|\n]", ","))
end

local parts = {}
local function EncodeRow(row)
    parts[1] = type(row.t) == "number" and Number(row.t) or ""
    parts[2] = row.e ~= nil and Text(row.e) or ""
    local count = 2
    for name, value in pairs(row) do
        if name ~= "t" and name ~= "e" then
            local kind = type(value)
            local field
            if kind == "string" then field = name .. "=" .. Text(value)
            elseif kind == "number" then field = name .. "#" .. Number(value)
            elseif kind == "boolean" then field = name .. (value and "+" or "-") end
            if field then count = count + 1; parts[count] = field end
        end
    end
    return table.concat(parts, ";", 1, count)
end

-- One job: rows (never changed after they were written) into text pieces.
local function Start(rows) return {rows = rows, index = 0, pieces = {}, open = {}, size = 0} end

local function Advance(job, count)
    local rows, open = job.rows, job.open
    local last = math.min(#rows, job.index + count)
    for index = job.index + 1, last do
        local text = EncodeRow(rows[index])
        if job.size > 0 and job.size + #text + 1 > PIECE then
            job.pieces[#job.pieces + 1] = table.concat(open, "|")
            open, job.size = {}, 0
            job.open = open
        end
        open[#open + 1] = text
        job.size = job.size + #text + 1
    end
    job.index = last
    if last < #rows then return false end
    if #open > 0 then job.pieces[#job.pieces + 1] = table.concat(open, "|"); job.open, job.size = {}, 0 end
    return true
end

function Log.Encode(rows)
    local job = Start(rows)
    Advance(job, #rows)
    return job.pieces
end

-- A list of rows that is still in the old form (tables)?
local function Raw(rows) return type(rows) == "table" and type(rows[1]) == "table" end

-- Encode owner[field] a little at a time, outside combat ------------------------
local jobs, ticking = {}, false

local function Finish(job)
    if job.owner[job.field] == job.rows then
        job.owner[job.field], job.owner.format = job.pieces, Log.FORMAT
    end
end

local function Stop()
    if ticking and EVENT_MANAGER then EVENT_MANAGER:UnregisterForUpdate(STEP_NAME) end
    ticking = false
end

function Log.Step()
    if IsUnitInCombat and IsUnitInCombat("player") == true then return end
    local job = jobs[1]
    if job and Advance(job, STEP_ROWS) then
        Finish(job)
        table.remove(jobs, 1)
    end
    if not jobs[1] then Stop() end
end

function Log.Later(owner, field)
    if not owner or not Raw(owner[field]) then return end
    local job = Start(owner[field])
    job.owner, job.field = owner, field
    jobs[#jobs + 1] = job
    if not ticking and EVENT_MANAGER and EVENT_MANAGER.RegisterForUpdate then
        EVENT_MANAGER:RegisterForUpdate(STEP_NAME, 100, Log.Step)
        ticking = true
    end
end

-- Everything still waiting, at once (the interface is about to be saved).
function Log.Flush()
    for _, job in ipairs(jobs) do Advance(job, #job.rows); Finish(job) end
    jobs = {}
    Stop()
end

-- What earlier versions saved --------------------------------------------------
local function CompactCharacter(data)
    local diagnostics = data.diagnostics
    if type(diagnostics) == "table" then
        -- The running list of that session: the fights hold the same rows, and
        -- every login of the character replaced it anyway.
        if Raw(diagnostics.trace) then diagnostics.trace = nil end
        for _, fight in ipairs(type(diagnostics.fights) == "table" and diagnostics.fights or {}) do
            if type(fight) == "table" and Raw(fight.trace) then fight.trace, fight.format = Log.Encode(fight.trace), Log.FORMAT end
        end
    end
    for _, fight in ipairs(type(data.fightLog) == "table" and data.fightLog or {}) do
        if type(fight) == "table" and Raw(fight.sequence) then
            fight.sequence, fight.format = Log.Encode(fight.sequence), Log.FORMAT
        end
    end
end

-- The saved table as the game loaded it: world, account, character. Every
-- character's is in memory, not only the one being played.
function Log.CompactSaved(saved)
    if type(saved) ~= "table" then return end
    for _, accounts in pairs(saved) do
        for _, characters in pairs(type(accounts) == "table" and accounts or {}) do
            for _, data in pairs(type(characters) == "table" and characters or {}) do
                if type(data) == "table" then pcall(CompactCharacter, data) end
            end
        end
    end
end
