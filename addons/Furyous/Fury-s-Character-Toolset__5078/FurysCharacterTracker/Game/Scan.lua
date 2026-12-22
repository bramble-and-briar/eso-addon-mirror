-- The reader. Reads the character you are logged in on, one tracked thing at a time (the files in
-- Trackers/). Everything is read once at login. After that each thing is read again only when one
-- of its own game events fires (a rank up reads skills, a recipe reads recipes...), a few seconds
-- later and never in combat.
-- 2026.12.13.02: those reads are done one tracked thing per step by a LibAsync task, which does
-- as many steps in a frame as this computer has time for (before: all of them in one frame).
-- /fct scan and the way out (logout, a loading screen) still read in one go.
local CT = FurysCharacterTracker
local U = CT.Util
local Scan = {}
CT.Scan = Scan

local SCAN_DELAY_MS = 3000   -- many events can arrive together (a stack of recipes): read once, when they settle
local SOON_MS = 400          -- for things you are looking at while they change (a writ handed in)

function Scan.CurrentName()
    return U.Plain(GetUnitName("player"))
end

-- The saved table of the character you are on, or nil before its first read.
function Scan.Current()
    return CT.sv.characters[GetCurrentCharacterId()]
end

-- Queue -------------------------------------------------------------------------------------

local waiting = {}        -- [part id] = true: parts to read at the next quiet moment
local waitingAll = false
local readTask = LibAsync:Create(CT.name .. "Read")
local run                 -- the read in steps that is going on: { c =, id =, parts =, at = }
local READ_WAIT_MS = 1000 -- a fight started in the middle of a read: look again this much later

function Scan:Queue(partId, soon)
    if partId then waiting[partId] = true else waitingAll = true end
    local key = CT.name .. "Scan"
    EVENT_MANAGER:UnregisterForUpdate(key)
    EVENT_MANAGER:RegisterForUpdate(key, soon and SOON_MS or SCAN_DELAY_MS, function()
        if IsUnitInCombat("player") then return end   -- try again in a moment
        -- A read in steps is still going: try again in a moment. (run.busy still set here means
        -- a tracker stopped on an error, which LibAsync has shown: that read is dropped.)
        if run and not run.busy then return end
        run = nil
        EVENT_MANAGER:UnregisterForUpdate(key)
        local parts = (not waitingAll) and waiting or nil
        waiting, waitingAll = {}, false
        self:RunInSteps(parts)
    end)
end

-- The way out: a read that was asked for but is still waiting (a few seconds, or for combat to
-- end) is done at once, so a change just before logout or /reloadui is saved.
function Scan:FlushQueued()
    if not waitingAll and next(waiting) == nil then return end
    EVENT_MANAGER:UnregisterForUpdate(CT.name .. "Scan")
    local parts = (not waitingAll) and waiting or nil
    waiting, waitingAll = {}, false
    self:Run(parts)
end

function Scan:Start()
    -- 2026.12.11.03: a character turned off in Settings > Characters to track is not read at all,
    -- and a part no tab on the board needs (Settings > Tabs to track) registers nothing.
    if not CT.Roster:Tracked(GetCurrentCharacterId(), Scan.CurrentName()) then return end
    -- Wait a few seconds after login: the game builds its skill data at the same moment.
    self:Queue()
    for _, tracker in ipairs(CT.Trackers.list) do
        if tracker.read and CT.Trackers.Reading(tracker.id) then
            local function queue(soon) self:Queue(tracker.id, soon == true) end
            for index, event in ipairs(tracker.events or {}) do
                EVENT_MANAGER:RegisterForEvent(CT.name .. "Scan_" .. tracker.id .. index, event, queue)
            end
            if tracker.start then tracker.start(queue, Scan.Current) end
        end
    end
    -- On the way out (logout, /reloadui, a loading screen): time played only moves while you play,
    -- and the rows for the Excel export are written once here instead of after every read.
    EVENT_MANAGER:RegisterForEvent(CT.name, EVENT_PLAYER_DEACTIVATED, function()
        self:FinishNow()   -- a read in steps that is under way is finished before the rows are written
        self:FlushQueued() -- 2026.12.21.05: and a read still waiting for its moment is done now (lost at logout before)
        CT.Roster:UpdatePlayed(GetCurrentCharacterId(), GetSecondsPlayed())
        CT.Roster:BuildExportRows()
    end)
end

-- A read of the parts named in `parts` ({ [part id] = true }), or of every part when it is nil,
-- as a table the steps below work through. A character with nothing saved yet is always read in
-- full. nil when this character is turned off.
local function NewRead(parts)
    local sv, id = CT.sv, GetCurrentCharacterId()
    if not CT.Roster:Tracked(id, Scan.CurrentName()) then return nil end
    local c = sv.characters[id]
    if not c or c.source ~= "live" then
        c, parts = { source = "live" }, nil
    end
    sv.account = sv.account or {}
    return { c = c, id = id, parts = parts, at = 1 }
end

-- One step of a read: the next tracked thing, or, after the last one, saving and redrawing.
-- Returns true while there is more to do.
local function ReadOne(r)
    local tracker = CT.Trackers.list[r.at]
    if not tracker then
        r.c.lastScan = GetTimeStamp()
        if not r.parts then r.c.v = CT.READ_VERSION end
        CT.Roster:Store(r.id, r.c)
        CT.Refresh()
        return false
    end
    r.at = r.at + 1
    if tracker.read and CT.Trackers.Reading(tracker.id) and (not r.parts or r.parts[tracker.id]) then
        tracker.read(r.c, CT.sv.account)
    end
    return true
end

local function ReadStep(task)
    local r = run
    if not r then return false end
    if IsUnitInCombat("player") then
        task:Delay(READ_WAIT_MS, ReadStep)
        return false
    end
    r.busy = true
    local more = ReadOne(r)
    r.busy = nil
    if not more then run = nil end
    return more
end

-- The read in steps (login, and after a game event).
function Scan:RunInSteps(parts)
    local r = NewRead(parts)
    if not r then return false end
    run = r
    readTask:Cancel()
    readTask:Call(ReadStep)
    return true
end

-- Finishes a read in steps at once (the way out; a read in one go asked for in the middle).
function Scan:FinishNow()
    local r = run
    if not r then return end
    readTask:Cancel()
    run = nil
    if r.busy then return end   -- it stopped on an error: nothing more to finish
    while ReadOne(r) do end
end

-- The read in one go (/fct scan).
function Scan:Run(parts)
    self:FinishNow()
    local r = NewRead(parts)
    if not r then return false end
    while ReadOne(r) do end
    return true
end

-- /fct ids: prints the language-neutral IDs of every tracked skill line and companion intro quest
-- this character has, ready to paste into Data/Lines.lua. Run it on an English client.
function Scan:PrintIds()
    local lineIds, questIds = {}, {}
    for _, skillType in ipairs({ SKILL_TYPE_WEAPON, SKILL_TYPE_ARMOR, SKILL_TYPE_WORLD, SKILL_TYPE_GUILD, SKILL_TYPE_AVA, SKILL_TYPE_TRADESKILL }) do
        for lineIndex = 1, GetNumSkillLines(skillType) do
            local lineId = GetSkillLineId(skillType, lineIndex)
            local name = U.Plain(GetSkillLineNameById(lineId))
            if CT.LINE_BY_NAME[name] then lineIds[#lineIds + 1] = string.format("[%d] = \"%s\"", lineId, name) end
        end
    end
    local questId = GetNextCompletedQuestId()
    while questId do
        local companion = CT.INTRO_QUEST_NAMES[zo_strlower(U.Plain(GetCompletedQuestInfo(questId)))]
        if companion then questIds[#questIds + 1] = string.format("[%d] = \"%s\"", questId, companion) end
        questId = GetNextCompletedQuestId(questId)
    end
    table.sort(lineIds); table.sort(questIds)
    U.Print("Skill line IDs (%d): %s", #lineIds, table.concat(lineIds, ", "))
    U.Print("Companion quest IDs (%d): %s", #questIds, table.concat(questIds, ", "))
    CT.sv.ids = { lines = lineIds, quests = questIds }   -- also saved, so they can be read from the file
end
