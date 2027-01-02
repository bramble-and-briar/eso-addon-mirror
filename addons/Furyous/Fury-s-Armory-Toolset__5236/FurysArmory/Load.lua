-- Fury's Armory Toolset: loading a variation, one step after the other.
--   1. Skills, morphs and both bars. If any bought skill differs, the game's free respec starts
--      (its short cast), the skills are filled in and saved. Bars alone need no respec.
--   2. Attributes, with the game's attribute respec, only when they differ.
--   3. Champion bar: only stars you already own, so it costs nothing.

local A = FurysArmory
A.loadInner = {}   -- what the Load files share
local I = A.loadInner
local EVENTS = A.name .. "Load"
local RESPEC_GAP_MS = 7000    -- the game's respec cooldown: real length unknown. 10 s until .14; 6 s got "on cooldown"; 7 s from .17.17
local COOLDOWN_TRIES = 3     -- a respec turned down for cooldown is tried again this many times

local function Clean(text) return zo_strformat("<<1>>", text or "") end
local function Note(text)
    I.job.notes[#I.job.notes + 1] = text
    local step = I.job.steps[I.job.step] or "skills"
    I.job.stepNotes[step] = I.job.stepNotes[step] or {}
    table.insert(I.job.stepNotes[step], text)
end

-- A wait the checklist shows on the running step (or, without the checklist, the pop-up).
local function Waiting(title, why, ms)
    I.job.waitText, I.job.waitUntil = why, GetGameTimeMilliseconds() + ms
    I.job.touched = GetFrameTimeSeconds() + ms / 1000   -- a wait it announced is not a hang
    if A.ChecklistShowing and A.ChecklistShowing(I.job.id) then
        A.RefreshChecklist(true)
    else
        A.WaitShow(title, why, ms)
    end
end

local function WaitOver()
    if I.job then I.job.waitText, I.job.waitUntil = nil, nil end
    A.WaitHide()
end

-- What the checklist needs to show a running load.
function A.LoadState()
    if not I.job then return nil end
    return { id = I.job.id, step = I.job.steps[I.job.step], notes = I.job.stepNotes, waitText = I.job.waitText, waitUntil = I.job.waitUntil,
             progress = I.job.progress, progressAt = I.job.progressAt }
end

-- Every timer and every answer a load waits for belongs to that one load. When the load is gone by
-- then (finished, or let go because it hung), the timer does nothing, so it can never push a later
-- load forward. Mine(fn) = fn, but only while the load that asked is running.
local function Touch() if I.job then I.job.touched = GetFrameTimeSeconds() end end

local function Mine(fn)
    local j = I.job
    return function(...)
        if j and I.job == j then
            Touch()
            fn(...)
        end
    end
end

local function Later(fn, ms)
    local mine = Mine(fn)
    zo_callLater(function() mine() end, ms)   -- a timer hands over its id: never pass that on
end

-- Champion points and bars are sent without waiting for the server, so the gear goes on meanwhile.
-- This waits for what is still open, calls go again and answers false; true = nothing is open.
local BARS_MS = 200
local function Settled(go)
    local j = I.job
    if j.cpOpen then j.cpThen = go return false end
    local left = (j.barsAt or -BARS_MS) + BARS_MS - GetGameTimeMilliseconds()
    if left > 0 then Later(go, left) return false end
    return true
end

local function Unlisten(event) EVENT_MANAGER:UnregisterForEvent(EVENTS, event) end
local function Listen(event, fn) EVENT_MANAGER:RegisterForEvent(EVENTS, event, fn) end

-- Respec cooldown measuring (alpha): the time since the last respec that went through.
local function SinceLast()
    local last = A.SV().lastRespecMs
    if not last then return "" end
    local secs = zo_round((GetGameTimeMilliseconds() - last) / 1000)
    -- Only respecs this addon saw are timed, so an old number says nothing; it shows only when it is
    -- recent
    if secs < 0 or secs > 120 then return "" end
    return zo_strformat(GetString(SI_FURYSARMORY_LAST_RESPEC_SECONDS_AGO), secs)
end

-- The game's own words for a result, or its number when it has none.
local function ResultText(prefix, result)
    local text = GetString(prefix, result)
    if text == nil or text == "" then
        text = zo_strformat(GetString(SI_FURYSARMORY_RESULT_2), tostring(result))
    end
    return Clean(text)
end

local function RespecFailText(result) return ResultText("SI_RESPECRESULT", result) end

I.RESPEC_GAP_MS, I.COOLDOWN_TRIES, I.Clean, I.Note, I.Waiting = RESPEC_GAP_MS, COOLDOWN_TRIES, Clean, Note, Waiting
I.WaitOver, I.Touch, I.Mine, I.Later, I.Unlisten, I.Listen = WaitOver, Touch, Mine, Later, Unlisten, Listen
I.SinceLast, I.ResultText, I.RespecFailText, I.Settled = SinceLast, ResultText, RespecFailText, Settled
