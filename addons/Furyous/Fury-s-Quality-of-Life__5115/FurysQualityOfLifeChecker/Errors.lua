-- Fury's Addon Checker: the error catcher (What is measured > Errors). While it is on, every Lua error is kept in
-- the saved data with the addon and the line it came from: the newest 100 different errors, until they are cleared.
-- It only listens to the game's error event, so the game's own error pop-up shows as before.

local C = FurysQualityOfLifeChecker

local EVENT_NAME = C.name .. "Errors"
local KEEP = 100        -- different errors kept: the newest
local MAX_TEXT = 1990   -- the saved data cuts text longer than 1999 bytes
local MAX_STACK = 30    -- lines of the stack kept per error

local byText            -- the first line of an error -> its entry, made on first use
local refreshSoon

local function Saved()
    local sv = C.SV()
    if not sv.errors then sv.errors = {} end
    return sv.errors
end

-- Text no longer than the saved data keeps, never cut inside a letter.
local function Cut(text)
    if #text <= MAX_TEXT then return text end
    local cut = MAX_TEXT
    while cut > 0 do
        local nextByte = string.byte(text, cut + 1)
        if nextByte < 128 or nextByte >= 192 then break end   -- not the middle of a UTF-8 letter
        cut = cut - 1
    end
    return string.sub(text, 1, cut) .. "..."
end

-- Where an error comes from: the first addon file named in it, "user:/AddOns/<Folder>/<file>:<line>".
local function Place(text)
    local folder, file, line = string.match(text, "user:/AddOns/([^/\n]+)/([^:\n]+):(%d+)")
    return folder or "", file or "", tonumber(line) or 0
end

local function Oldest(list)
    local oldest = 1
    for i = 2, #list do
        if list[i].last < list[oldest].last then oldest = i end
    end
    return oldest
end

-- The open Errors view shows a new error half a second later, however many come in that time.
local function RefreshSoon()
    if refreshSoon then return end
    refreshSoon = true
    zo_callLater(function()
        refreshSoon = false
        pcall(C.RefreshView, "errors")   -- check-ok no-pcall
    end, 500)
end

local function Catch(text)
    local first = Cut(string.match(text, "^[^\n]*"))
    local now = GetTimeStamp()
    if not byText then
        byText = {}
        for _, kept in ipairs(Saved()) do byText[kept.text] = kept end
    end
    local entry = byText[first]
    if entry then
        entry.n, entry.last = entry.n + 1, now
        RefreshSoon()
        return
    end
    local list = Saved()
    if #list >= KEEP then
        byText[table.remove(list, Oldest(list)).text] = nil
    end
    -- The game's short form of the error: without the <Locals> parts, which are long and can hold names.
    text = string.gsub(text, "<Locals>.-</Locals>\n?", "")
    local folder, file, line = Place(text)
    local stack = {}
    for stackLine in string.gmatch(text, "\n([^\n]+)") do
        if #stack >= MAX_STACK then break end
        stack[#stack + 1] = Cut(stackLine)
    end
    entry = { text = first, addon = folder, file = file, line = line, n = 1, first = now, last = now, stack = stack }
    list[#list + 1] = entry
    byText[first] = entry
    RefreshSoon()
end

local function OnError(_, text)
    if type(text) ~= "string" or text == "" then return end
    pcall(Catch, text)   -- check-ok no-pcall: never an error of its own while it handles one
end

C.measures.errors = {
    start = function() EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_LUA_ERROR, OnError) end,
    stop = function() EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_LUA_ERROR) end,
}

-- The kept errors: { text = first line, addon = folder, file =, line =, n = times, first =, last = (GetTimeStamp),
-- stack = { lines } }. Empty when none were caught.
function C.Errors()
    return C.SV().errors or {}
end

function C.ClearErrors()
    C.SV().errors = nil
    byText = nil
end
