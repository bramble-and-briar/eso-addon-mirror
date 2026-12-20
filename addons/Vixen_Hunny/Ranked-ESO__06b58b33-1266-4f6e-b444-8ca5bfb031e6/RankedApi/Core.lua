-- Ranked API - add-on side. URL-push.
--
--   1. Player logs in at your website, copies a 16-character key.
--   2. In game: /rankedkey <key>, or enter it in Settings > Add-ons > Ranked API.
--      Saved to SavedVariables while "Remember code" is on (the default).
--   (Optional) /rankedqueue joins a ranked queue via the in-game Group Finder (Queue.lua).
--   3. When a duel ends, the add-on saves the result locally (SavedVariables) and asks
--      whether to upload it (Prompt.lua). Yes signs it and opens your /submit URL via the browser.
--      The code is NEVER in the URL, only the HMAC.
--   4. Finished battlegrounds go the same way (BattlegroundRecorder.lua, Battlegrounds.lua).
--   5. So does each visit to Cyrodiil, recorded here (Cyrodiil.lua).

local ADDON = "RankedApi"
local R = _G[ADDON] or {}
_G[ADDON] = R
R.version = "0.9.1"
R.name = ADDON

-- CHANGE THIS to your server's public HTTPS origin.
local BASE = "https://eso.demoness.site"
R.BASE = BASE

local SV_NAME = "RankedApi_SV"
local SV_VERSION = 1
local MAX_RECORDS = 500 -- oldest are dropped past this

local SV_DEFAULTS = {
    wins = 0,
    losses = 0,
    records = {}, -- oldest first: { opponent, won, myScore, oppScore, zone, ended, sent }
    rememberCode = true,   -- save the key between sessions
    code = nil,            -- the saved code (only while rememberCode is on)
    duelAuto = true,       -- ask to upload after each duel
    bgAuto = true,         -- ask to upload each finished battleground when you leave it (Battlegrounds.lua)
    bgFull = true,         -- the whole scoreboard, not just the scores (takes a few links)
    bgMatches = {},        -- finished battlegrounds, oldest first
    cyroRecord = true,     -- record your visits to Cyrodiil (Cyrodiil.lua)
    cyroAuto = true,       -- ask to upload each one when you leave
    cyroSessions = {},     -- oldest first
    queueMode = "duel1v1", -- default queue for /rankedqueue
}

-- Queues the player can join (Group Finder listing title is "[Ranked] <name>").
R.QUEUE_MODES = {
    { id = "duel1v1", name = "1v1 Duel" },
}

function R.GetQueueModeName(id)
    for _, m in ipairs(R.QUEUE_MODES) do
        if m.id == id then return m.name end
    end
    return id
end

local sessionCode = nil -- the website key; mirrored to R.sv.code while rememberCode is on

local function urlencode(s)
    return (tostring(s):gsub("[^%w%-%_%.%~]", function(ch)
        return string.format("%%%02X", string.byte(ch))
    end))
end

R.UrlEncode = urlencode

-- Canonical payload. MUST byte-match the server. Names lowercased.
local function Canonical(me, opponent, won, myScore, oppScore, zone, ended)
    return string.format("RA1|%s|%s|%d|%d|%d|%d|%d",
        string.lower(me), string.lower(opponent),
        won and 1 or 0, myScore, oppScore, zone, ended)
end

---------------------------------------------------------------------------
-- Saved records
---------------------------------------------------------------------------
function R.GetRecords()
    return R.sv and R.sv.records or {}
end

function R.GetTotals()
    if not R.sv then return 0, 0 end
    return R.sv.wins, R.sv.losses
end

local function SaveRecord(rec)
    if not R.sv then return end
    local records = R.sv.records
    records[#records + 1] = rec
    while #records > MAX_RECORDS do table.remove(records, 1) end
    if rec.won then R.sv.wins = R.sv.wins + 1 else R.sv.losses = R.sv.losses + 1 end
    if R.OnRecordsChanged then R.OnRecordsChanged() end
end

function R.ClearRecords()
    if not R.sv then return end
    R.sv.records = {}
    R.sv.wins, R.sv.losses = 0, 0
    if R.OnRecordsChanged then R.OnRecordsChanged() end
end

---------------------------------------------------------------------------
-- Code: the website's 16-character key, or the 5 digits older accounts have until
-- they log in on the website again. Saved to SavedVariables while rememberCode is on.
---------------------------------------------------------------------------
local function IsValidCode(code)
    return type(code) == "string" and (code:match("^%d%d%d%d%d$") ~= nil or (#code == 16 and code:match("^%w+$") ~= nil))
end

function R.HasCode() return sessionCode ~= nil end
function R.GetCode() return sessionCode end

function R.SetCode(code)
    code = tostring(code or ""):gsub("%s+", ""):lower()
    if not IsValidCode(code) then return false end
    sessionCode = code
    if R.sv and R.sv.rememberCode then R.sv.code = code end
    if R.OnRecordsChanged then R.OnRecordsChanged() end
    return true
end

function R.ClearCode()
    sessionCode = nil
    if R.sv then R.sv.code = nil end
    if R.OnRecordsChanged then R.OnRecordsChanged() end
end

function R.GetRememberCode() return R.sv ~= nil and R.sv.rememberCode end

function R.SetRememberCode(remember)
    if not R.sv then return end
    R.sv.rememberCode = remember and true or false
    R.sv.code = (remember and sessionCode) or nil
end

function R.GetDefaultQueueMode()
    return (R.sv and R.sv.queueMode) or R.QUEUE_MODES[1].id
end

function R.SetDefaultQueueMode(mode)
    if R.sv then R.sv.queueMode = mode end
end

---------------------------------------------------------------------------
-- Submission
---------------------------------------------------------------------------
-- Signs a record with the website key and opens the browser.
-- Uses the record's own `ended` timestamp, so resubmitting is identical.
function R.SubmitRecord(rec)
    if not sessionCode then
        d("|cff5555[Ranked API] No code set. Log in on the website and run /rankedkey <code>.|r")
        return false
    end
    if not rec or not rec.opponent or rec.opponent == "" then return false end
    local me      = GetDisplayName()
    local payload = Canonical(me, rec.opponent, rec.won,
        rec.myScore or 0, rec.oppScore or 0, rec.zone or 0, rec.ended)
    local code    = R.Crypto.HmacSha256Hex(sessionCode, payload)

    local url = string.format("%s/submit?account=%s&payload=%s&code=%s",
        BASE, urlencode(me), urlencode(payload), code)

    RequestOpenUnsafeURL(url)
    -- We can't see whether the player confirmed the browser dialog, only that it opened.
    rec.sent = true
    if R.OnRecordsChanged then R.OnRecordsChanged() end
    d("[Ranked API] Opening browser to report the match (click Confirm).")
    return true
end

-- Opens the website's full (server-verified) ladder. Needs a /ladder page on BASE.
function R.OpenLadderWebsite()
    RequestOpenUnsafeURL(BASE .. "/ladder")
end

-- Opens BASE/api/ladder.csv; the browser downloads it if the server sends
-- Content-Disposition: attachment (add-ons can't write files themselves).
function R.DownloadLadderCsv()
    RequestOpenUnsafeURL(BASE .. "/api/ladder.csv")
    d("[Ranked API] Opening browser to download the ladder CSV (click Confirm).")
end

local function MakeRecord(opponent, won, myScore, oppScore, zoneId)
    return {
        opponent = opponent,
        won      = won and true or false,
        myScore  = myScore or 0,
        oppScore = oppScore or 0,
        zone     = zoneId or 0,
        ended    = GetTimeStamp(),
        sent     = false,
    }
end

-- Saves the finished match locally, then asks whether to submit it.
function R.RecordMatch(opponent, won, myScore, oppScore, zoneId)
    if not opponent or opponent == "" then return end
    local rec = MakeRecord(opponent, won, myScore, oppScore, zoneId)
    SaveRecord(rec)
    if not R.sv.duelAuto then return end
    if not sessionCode then
        R.SubmitRecord(rec) -- only says that there's no code
        return
    end
    R.AskUpload(string.format("Duel against %s: %s.", opponent, rec.won and "Victory" or "Defeat"),
        function() R.SubmitRecord(rec) end)
end

---------------------------------------------------------------------------
-- Record a match automatically when a duel finishes.
-- EVENT_DUEL_FINISHED(eventCode, result, wasLocalPlayersResult,
--                     opponentCharacterName, opponentDisplayName, opponentAllianceId)
-- `result` is a DUEL_RESULT_* value; `wasLocalPlayersResult` says whose view it is.
---------------------------------------------------------------------------
local function OnDuelFinished(_, result, wasLocalPlayersResult, _, opponentDisplayName)
    -- Normalise to "did the local player win?"
    local localWon
    if result == DUEL_RESULT_WON then
        localWon = true
    elseif result == DUEL_RESULT_LOST or result == DUEL_RESULT_FORFEIT then
        localWon = false
    else
        return -- draw / abandoned / unknown: don't record
    end
    -- If the result was reported from the opponent's perspective, flip it.
    if wasLocalPlayersResult == false then
        localWon = not localWon
    end

    local opponent = opponentDisplayName
    if not opponent or opponent == "" then return end

    -- A finished duel ends a queue match.
    if R.OnQueueDuelFinished then R.OnQueueDuelFinished() end

    local zoneId = GetZoneId(GetUnitZoneIndex("player"))
    -- Single duel = one round: winner 1, loser 0.
    R.RecordMatch(opponent, localWon, localWon and 1 or 0, localWon and 0 or 1, zoneId)
end

local function OnAddOnLoaded(_, name)
    if name ~= ADDON then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON, EVENT_ADD_ON_LOADED)

    R.sv = ZO_SavedVars:NewAccountWide(SV_NAME, SV_VERSION, nil, SV_DEFAULTS)
    if R.sv.rememberCode and IsValidCode(R.sv.code) then
        sessionCode = R.sv.code
    else
        R.sv.code = nil
    end

    EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_DUEL_FINISHED, OnDuelFinished)

    if R.InitializeBattlegrounds then R.InitializeBattlegrounds() end
    if R.InitializeCyrodiil then R.InitializeCyrodiil() end
    if R.InitializeQueue then R.InitializeQueue() end
    if R.InitializeGamepad then R.InitializeGamepad() end
    if R.Cyrodiil and R.Cyrodiil.UI then R.Cyrodiil.UI:Initialize() end
    if R.InitializeSettings then R.InitializeSettings() end
end
EVENT_MANAGER:RegisterForEvent(ADDON, EVENT_ADD_ON_LOADED, OnAddOnLoaded)

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
-- /rankedkey <code> : set the website key (saved if "Remember code" is on).
SLASH_COMMANDS["/rankedkey"] = function(arg)
    if not R.SetCode(arg) then
        d("[Ranked API] Usage: /rankedkey <key from the website>")
        return
    end
    if R.GetRememberCode() then
        d("[Ranked API] Code set and saved.")
    else
        d("[Ranked API] Code set for this session (not saved; re-enter after /reloadui).")
    end
end

-- /rankedforget : clear the code from memory and SavedVariables.
SLASH_COMMANDS["/rankedforget"] = function()
    R.ClearCode()
    d("[Ranked API] Code cleared.")
end

-- /ranked : open the gamepad records screen, or print a summary in keyboard mode.
SLASH_COMMANDS["/ranked"] = function()
    if IsInGamepadPreferredMode() and R.ShowGamepad then
        R.ShowGamepad()
        return
    end
    local wins, losses = R.GetTotals()
    d(string.format("[Ranked API] Record: %d W / %d L", wins, losses))
    local q = R.GetQueue()
    d("[Ranked API] Queue: " .. (q and (R.GetQueueModeName(q.mode) .. " - " .. R.GetQueueStatusText(q)) or "not queued"))
    local records = R.GetRecords()
    for i = #records, math.max(1, #records - 9), -1 do
        local rec = records[i]
        d(string.format("  %s vs %s  %d-%d  %s%s",
            rec.won and "|c55ff55WIN|r" or "|cff5555LOSS|r",
            rec.opponent, rec.myScore, rec.oppScore,
            GetDateStringFromTimestamp(rec.ended),
            rec.sent and "" or "  (not sent)"))
    end
end

-- /rankedqueue [mode] : join a queue (default: first mode).
SLASH_COMMANDS["/rankedqueue"] = function(arg)
    arg = (arg or ""):gsub("%s+", "")
    local mode = arg ~= "" and arg or R.GetDefaultQueueMode()
    for _, m in ipairs(R.QUEUE_MODES) do
        if m.id == mode then R.JoinQueue(mode) return end
    end
    local ids = {}
    for _, m in ipairs(R.QUEUE_MODES) do ids[#ids + 1] = m.id end
    d("[Ranked API] Unknown queue. Options: " .. table.concat(ids, ", "))
end

-- /rankedleave : leave the current queue.
SLASH_COMMANDS["/rankedleave"] = function()
    R.LeaveQueue()
end

-- /ladder (and /rankedladder) : download the ladder as CSV via the browser.
-- /ladder is only claimed if no other add-on registered it first.
SLASH_COMMANDS["/rankedladder"] = function() R.DownloadLadderCsv() end
if not SLASH_COMMANDS["/ladder"] then
    SLASH_COMMANDS["/ladder"] = SLASH_COMMANDS["/rankedladder"]
end

-- /rankedclear : wipe saved history.
SLASH_COMMANDS["/rankedclear"] = function()
    R.ClearRecords()
    d("[Ranked API] Saved records cleared.")
end

-- /rankedtest : fake a finished duel so you can watch the browser round-trip.
-- Not saved to history.
SLASH_COMMANDS["/rankedtest"] = function()
    R.SubmitRecord(MakeRecord("@SomeFriend", true, 1, 0, 0))
end
