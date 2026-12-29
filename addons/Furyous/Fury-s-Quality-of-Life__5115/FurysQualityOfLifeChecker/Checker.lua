-- Fury's Addon Checker: the in-game part of the addon checker in Fury's Quality of Life. It shows what the
-- Windows helper found in addon files (Data/Results.lua, written by the helper) and what it measures in game while
-- a switch in What is measured is on. This addon's code was written with the assistance of AI, working from my
-- designs and direction. License: PolyForm Noncommercial 1.0.0.

FurysQualityOfLifeChecker = {}
local C = FurysQualityOfLifeChecker
local S = LibFury:Texts("FurysQualityOfLifeChecker")
C.S = S
-- The name in the game's key bindings menu (Bindings.xml), in the game's language.
ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFECHECKER_WINDOW", S.BINDING_WINDOW)
ZO_CreateStringId("SI_BINDING_NAME_FURYSQUALITYOFLIFECHECKER_RECORD", S.BINDING_RECORD)

C.name = "FurysQualityOfLifeChecker"
C.title = "Fury's QoL Addon Toolset"
C.version = "2026.12.26.03"
-- The newest helper on GitHub (the helper's tests hold it to AddonChecker/version.json), so results from an
-- older helper get a line that a newer one is out.
C.NEWEST_HELPER = "1.2.3"
C.HELPER_URL = "https://github.com/AlbertHoffpauir/Fury-s-Quality-of-Life/tree/main/AddonChecker"

local DAY = 86400
-- A load that comes this many seconds or less after ReloadUI was called is that reload, not a login.
local RELOAD_GAP = 300

local defaults = {
    welcomed = false,
    view = "start",      -- startShown: Overview was shown once, also to those who had the window before it
    -- Code check
    addon = "all",
    level = 0,       -- 0 every level, else 1 must fix, 2 should fix, 3 tidy
    rule = "all",
    sort = { col = "level", desc = false },
    -- What is measured: on[id] = true while a switch is on (all off on a new install). Everything turns off
    -- again offAfter days after a switch was last turned on (0 = never); offAt is that time.
    on = {},
    offAfter = 7,
    -- Errors
    errAddon = "all",
    errSort = { col = "last", desc = true },
    -- Speed: the last 10 recordings, newest first (Recorder.lua). runId = the one shown (its time), nil = the newest;
    -- compareId = the one beside it in Addons, 0 = none. recordAfterLoad: Record a reload records after the next load.
    runs = {},
    compareId = 0,
    speedShow = "addons",   -- addons, functions or seconds
    speedAddon = "all",     -- Functions: one addon's functions, or all
    speedSort = {},         -- per show: { col =, desc = }
    recordSeconds = 60,
    -- Load times: the last 10 timed loads, newest first (LoadTimes.lua). loadId = the one shown, nil = the newest.
    loads = {},
    loadSort = { col = "ms", desc = true },
    -- Freezes and crashes (Session.lua keeps freezes and sessions, made on first use): what the view shows, and the
    -- sort per show. releaseCheck: "armed" by Set up for > Release check, "recording" while its recording runs.
    sessionShow = "sessions",
    sessionSort = {},
}

local sv
function C.SV() return sv end

-- "1.10.0" is newer than "1.9.2": the parts are compared as numbers.
function C.Newer(a, b)
    local x, y = {}, {}
    for n in string.gmatch(a or "", "%d+") do x[#x + 1] = tonumber(n) end
    for n in string.gmatch(b or "", "%d+") do y[#y + 1] = tonumber(n) end
    for i = 1, math.max(#x, #y) do
        if (x[i] or 0) ~= (y[i] or 0) then return (x[i] or 0) > (y[i] or 0) end
    end
    return false
end

-- The helper's results, or nil when the file holds none (or something this addon can't read).
function C.Results()
    local r = FurysQualityOfLifeChecker_Results
    if type(r) ~= "table" or type(r.addons) ~= "table" then return nil end
    return r
end

-- Text from addon files is shown as written: a single | would start a color or a picture in a label.
function C.Shown(text) return (string.gsub(text, "|", "||")) end

-- A rule's text: this addon's own wording (in the game's language) when it knows the rule, else the
-- English the helper sent with the results. field = name, found, why or fix.
function C.RuleText(id, field)
    local key = "R_" .. string.upper((string.gsub(id or "", "%-", "_"))) .. "_" .. string.upper(field)
    local own = rawget(S, key)
    if own then return own end
    local r = C.Results()
    local sent = r and type(r.texts) == "table" and r.texts[id]
    return type(sent) == "table" and sent[field] and C.Shown(sent[field]) or (field == "name" and id or "")
end

-- The helper's English text of a rule, for the fix list (always English, for an AI assistant).
function C.EnglishText(id, field)
    local r = C.Results()
    local sent = r and type(r.texts) == "table" and r.texts[id]
    return type(sent) == "table" and sent[field] or ""
end

-- {1}, {2} ... in a rule's text become what the helper found (a name, a number).
function C.Fill(text, args)
    return (string.gsub(text or "", "{(%d)}", function(n) return args[tonumber(n)] or "" end))
end

-- What is measured: the switches. Each measure's file adds itself here: C.measures[id] = { start =, stop = }.
-- Nothing runs while its switch is off. start(true) = started while the UI loads, before you are in the world.
C.measures = {}

function C.IsOn(id) return sv.on[id] == true end

function C.AnyOn() return next(sv.on) ~= nil end

-- What is on now, A to Z by name, for the pop-ups and the window ("Errors, Freezes"). running: only the measures
-- that keep running, not the ones that wait for the next load.
function C.OnNames(running)
    local names = {}
    for id in pairs(sv.on) do
        if not (running and C.measures[id] and C.measures[id].nextLoad) then
            names[#names + 1] = S["M_" .. string.upper(id)] or id
        end
    end
    table.sort(names)
    return table.concat(names, ", ")
end

-- Milliseconds with one decimal under 100, whole above, and seconds with one decimal (the game's decimal mark).
function C.Ms(ms)
    ms = ms or 0
    if ms < 100 then return C.Theme.Fmt("%.1f ms", ms) end
    return C.Theme.Num(zo_round(ms)) .. " ms"
end

function C.Sec(ms) return C.Theme.Fmt("%.1f s", (ms or 0) / 1000) end

-- Text no longer than n bytes, never cut inside a letter.
function C.Short(text, n)
    if #text <= n then return text end
    while n > 0 do
        local nextByte = string.byte(text, n + 1)
        if nextByte < 128 or nextByte >= 192 then break end
        n = n - 1
    end
    return string.sub(text, 1, n)
end

-- The login pop-up comes once per login, not after every reload: ReloadUI marks the time it was called. The mark
-- only goes in while something is measured.
local watchingReloads
local function WatchReloads()
    if watchingReloads then return end
    watchingReloads = true
    ZO_PreHook("ReloadUI", function()
        if C.AnyOn() then sv.reloadAt = GetTimeStamp() end
    end)
end

-- The days count again from the last switch turned on.
local function SetOffAt()
    sv.offAt = (C.AnyOn() and sv.offAfter > 0) and GetTimeStamp() + sv.offAfter * DAY or nil
end

function C.SetOn(id, on)
    local measure = C.measures[id]
    if not measure or C.IsOn(id) == (on == true) then return end
    if on then
        sv.on[id] = true
        WatchReloads()
        if not measure.nextLoad then measure.start() end
        SetOffAt()
    else
        sv.on[id] = nil
        measure.stop()
        if not C.AnyOn() then sv.offAt = nil end
    end
    C.Refresh()
end

function C.AllOff()
    local ids = {}
    for id in pairs(sv.on) do ids[#ids + 1] = id end
    for _, id in ipairs(ids) do C.SetOn(id, false) end
end

function C.SetOffAfter(days)
    sv.offAfter = days
    SetOffAt()
    C.Refresh()
end

-- "It all turns off by itself on Dec 31." or "It stays on until you turn it off."
function C.OffText()
    if sv.offAt then return string.format(S.OFF_ON_DATE, C.Theme.Date(sv.offAt)) end
    return S.OFF_NEVER
end

local function Help()
    C.Theme.Chat(string.format(GetString(SI_LIBFURY_W_N_VN_COMMANDS_2), C.title, C.version))
    C.Theme.Chat(S.HELP_OPEN)
    C.Theme.Chat(S.HELP_RECORD)
    C.Theme.Chat(S.HELP_STOP)
    C.Theme.Chat(S.HELP_RELOAD)
    C.Theme.Chat(S.HELP_OFF)
    C.Theme.SlashHelp("/fchecker", "start", "move")
end

local function TurnAllOff()
    if not C.AnyOn() then
        C.Theme.Chat(S.NOTHING_ON)
        return
    end
    local names = C.OnNames()
    C.AllOff()
    C.Theme.Chat(string.format(S.ALL_OFF_DONE, names))
end

local function Slash(args)
    local first, rest = string.match(args or "", "^%s*(%S*)%s*(.-)%s*$")
    local word = zo_strlower(first or "")
    if word == "" then
        C.ToggleWindow()
    elseif word == "start" or word == "guide" then
        C.ShowGuide()
    elseif word == "record" then
        C.Rec.Start(tonumber(rest) or sv.recordSeconds, "manual")
    elseif word == "stop" then
        C.Rec.Stop()
    elseif word == "reload" then
        C.RecordReload()
    elseif word == "off" then
        TurnAllOff()
    elseif not C.Theme.SlashWord(word) then
        Help()
    end
end

local loginNote   -- the pop-up for this login, if there is one

local function OnPlayerActivated()
    EVENT_MANAGER:UnregisterForEvent(C.name, EVENT_PLAYER_ACTIVATED)
    C.Theme.Welcome(sv, "welcomed", S.WELCOME)
    if loginNote then C.Theme.Note(loginNote, "warn", 8000) end
    loginNote = nil
end

-- At load: everything off once its days have passed (with a pop-up that says so), else whatever is on starts again,
-- with a pop-up at a login (not at a reload) that says what runs.
local function StartMeasures()
    local now = GetTimeStamp()
    local reload = sv.reloadAt ~= nil and now >= sv.reloadAt and now - sv.reloadAt <= RELOAD_GAP
    sv.reloadAt = nil
    for id in pairs(sv.on) do
        if not C.measures[id] then sv.on[id] = nil end   -- a measure an older or newer version had
    end
    if sv.releaseCheck == "recording" then sv.releaseCheck = nil end   -- a reload lost that recording
    if not sv.on.load then sv.recordAfterLoad, sv.showLoad, sv.releaseCheck = nil, nil, nil end
    if not C.AnyOn() then
        sv.offAt = nil
        return
    end
    if sv.offAt and now >= sv.offAt then
        loginNote = string.format(S.TURNED_OFF, C.OnNames())
        sv.on, sv.offAt = {}, nil
        return
    end
    WatchReloads()
    for id in pairs(sv.on) do C.measures[id].start(true) end
    local running = C.OnNames(true)
    if not reload and running ~= "" then
        loginNote = string.format(S.MEASURING, running) .. " " .. C.OffText()
    end
end

local function OnAddOnLoaded(_, name)
    if name ~= C.name then return end
    EVENT_MANAGER:UnregisterForEvent(C.name, EVENT_ADD_ON_LOADED)
    sv = C.Theme.SavedVars("FurysQualityOfLifeChecker_SV")
    for key, value in pairs(defaults) do
        if sv[key] == nil then sv[key] = type(value) == "table" and ZO_ShallowTableCopy(value) or value end
    end
    if not sv.startShown then sv.view, sv.startShown = "start", true end
    C.Theme.Slash(Slash, "/furychecker", "/fchecker")
    StartMeasures()
    if not sv.welcomed or loginNote then
        EVENT_MANAGER:RegisterForEvent(C.name, EVENT_PLAYER_ACTIVATED, OnPlayerActivated)
    end
end

EVENT_MANAGER:RegisterForEvent(C.name, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
