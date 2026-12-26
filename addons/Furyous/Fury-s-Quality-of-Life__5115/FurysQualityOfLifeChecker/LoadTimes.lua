-- Fury's Addon Checker: the Load times measure, the load stopwatch of Fury's Performance Toolset. At the next reload
-- or login, every addon that loads after this one gets the time since the addon before it: its own files plus the
-- start-up work just before it. No recorder runs during the load. When you are in the world, the load is kept and
-- the switch turns itself off.

local C = FurysQualityOfLifeChecker
local S = C.S

local NAME = "FurysQualityOfLifeCheckerLoad"
local MAX_LOADS = 10

local load   -- the load being timed

local function OnAnyAddOnLoaded(_, name)
    if name == C.name then return end
    local now = GetGameTimeMilliseconds()
    load.addons[#load.addons + 1] = { k = name, ms = now - load.last }
    load.last = now
end

local function Stop()
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_PLAYER_ACTIVATED)
    load = nil
end

-- You are in the world. A Record a reload starts its recording now, never during the load: on a big setup the
-- recorder slows the load so much that the server can drop you.
local function OnArrived()
    local now = GetGameTimeMilliseconds()
    local done = { time = GetTimeStamp(), addons = load.addons, rest = now - load.last, total = now - load.start }
    Stop()
    local titles = C.Rec.Titles()
    done.titles = {}
    for _, a in ipairs(done.addons) do done.titles[a.k] = titles[a.k] or a.k end
    local sv = C.SV()
    table.insert(sv.loads, 1, done)
    while #sv.loads > MAX_LOADS do table.remove(sv.loads) end
    sv.loadId = nil   -- show the new load
    C.SetOn("load", false)
    C.Theme.Note(string.format(S.LOAD_DONE, C.Sec(done.total)), "good", 8000)
    local record, show = sv.recordAfterLoad, sv.showLoad
    sv.recordAfterLoad, sv.showLoad = nil, nil
    if record then
        C.Rec.Start(sv.recordSeconds, "login")
    elseif sv.releaseCheck == "armed" then
        C.AskReleaseRecording()
    elseif show then
        C.ShowView("load")
    end
end

local function Start()
    local now = GetGameTimeMilliseconds()
    load = { start = now, last = now, addons = {} }
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnAnyAddOnLoaded)
    EVENT_MANAGER:RegisterForEvent(NAME, EVENT_PLAYER_ACTIVATED, OnArrived)
end

-- nextLoad: turning it on only gets it ready. It runs at the next load, and C.SetOn does not start it.
C.measures.load = { start = Start, stop = Stop, nextLoad = true }

-- The loads kept, newest first, and the one the Load times view shows: the picked one, else the newest.
function C.Loads() return C.SV().loads end

function C.ShownLoad()
    local sv = C.SV()
    for _, l in ipairs(sv.loads) do
        if l.time == sv.loadId then return l end
    end
    return sv.loads[1]
end

-- Time a reload (the Load times view): reloads now with the stopwatch on, then opens this view. Asks first, and
-- waits while a recording runs or is counted (a reload would lose it).
function C.TimeReload()
    local state = C.Rec.State()
    if state == "recording" then
        C.Theme.Chat(S.ALREADY_RECORDING)
    elseif state == "counting" then
        C.Theme.Chat(S.STILL_COUNTING)
    else
        C.Theme.Confirm(S.TIME_TITLE, S.TIME_TEXT, S.TIME_YES, function()
            C.SV().showLoad = true
            C.SetOn("load", true)
            ReloadUI("ingame")
        end)
    end
end
