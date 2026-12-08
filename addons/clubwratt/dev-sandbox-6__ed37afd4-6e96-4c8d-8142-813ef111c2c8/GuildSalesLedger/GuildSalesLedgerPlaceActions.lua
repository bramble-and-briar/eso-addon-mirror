-- GuildSalesLedgerPlaceActions.lua: where a guild's trader stands this week, asked of the Smart
-- Trader add-on at the moment a surface shows a trader (its read-only API, SmartTrader.API).
--
-- The user, 2026-12-06 15:50: "guild traders change locations every week. The Smart Trader add-on
-- knows the location for where that guild currently is, but when it comes to storing data, we
-- shouldn't be storing the city that we found a listing in (because that changes every week)."
-- And, the same day: "Pretty much, when we're recording the location, sometimes it's recording the
-- place that I accessed my bank from, which is not actually the city that the trader is in. We
-- want to use the Smart Trader add-on to determine the actual locations".
--
-- So nothing is recorded when a store is opened, and every surface that names a trader's place
-- asks here: by the guild's id, then by its name where the id is not held. What Smart Trader
-- answers is shown as it answers it (its city and zone joined by ScanUtils.Where, a city alone, a
-- zone alone); a trader it does not know, a guild it does not hold, Smart Trader absent, older than
-- 2.2.0 (no API) or not yet past its load event: no place, never where the player stood.
--
-- A known answer is kept in memory by guild until its validUntil (the trader week's end) or a
-- callback of Smart Trader's (a scan, the week's clearing, a kiosk looked at), which only sets a
-- flag. An unknown answer is asked again the next time, at most once a frame for one guild, since
-- a list of a few hundred rows names the same few traders over and over.
--
-- The stands. The user, 2026-12-06 about 22:00, on a later feature: "that would mean that we would
-- need to track some sort of data about the location that the trader was in and where an item was
-- likely sold. You would need to account for the fact that guild trader locations do rotate. I
-- think it's every Tuesday". So when a scan of a trader is kept (ScanActions' Finish), Smart
-- Trader's answer for this trader week is noted beside the scans (Place.NoteStand: never with a
-- listing, never where the player stands, nothing where Smart Trader does not know it), only
-- where it differs from that guild's newest, the newest 13 a guild; Place.StandAt reads it. Saved
-- (Store.Stands): each place once, as Smart Trader's city and zone ("Mournhold/Deshaan", "Suport/",
-- "/Bleakrock Isle": its API has no id for a city), and a guild's stands as packed text,
-- "since,place;" newest last. A Forget of the scans forgets them; nothing else writes them.
--
-- The kiosks. James, 2026-12-08 about 01:00: "we want to get the trader locations in by tomorrow
-- because there's going to be a flip of where the traders are located. We have some traffic
-- information about the guilds in the cities right now, but the actual kiosks for the traders: we
-- probably want to get that information stored before they all flip locations." So a place is
-- saved with its kiosk where Smart Trader names the trader (its record.traderName): "Mournhold/
-- Deshaan/Ghatrugh", city, zone and trader's name. A place saved before has no third part and
-- reads as it did, its kiosk not known; it is never rewritten, and a guild whose newest stand is
-- that place gets a second entry, the place with its kiosk. And the stands are noted for every
-- guild at once (Place.Sweep, below): once Smart Trader is ready after a load and after each of
-- its callbacks, for every guild Smart Trader holds and every guild the add-on holds scans or
-- gone listings of, in the add-on's own steps. Capture only: nothing shown reads the kiosk yet.
local GSL = GuildSalesLedger
local ScanUtils = GSL.ScanUtils

local Place = {}

Place.CALLBACK_KEY = "GuildSalesLedger"

local scratch = {}          -- the one table Smart Trader fills (its `into`): no table is made a question
local keptWhere = {}        -- [guildId] = the place Smart Trader answered, "Mournhold, Deshaan"
local keptStand = {}        -- [guildId] = the same as saved with the stands, "Mournhold/Deshaan"
local keptUntil = {}        -- [guildId] = until when it holds (the answer's validUntil)
local unknownAt = {}        -- [guildId] = the frame in which Smart Trader did not know it
local keptFrom = nil        -- the API those answers came from
local changed = false       -- a callback came: what is kept is let go at the next question
local registeredWith = nil  -- the API the callback is registered with
local erred = false         -- an error of the API's was logged

local SweepAfterChange      -- below: a sweep of every guild's stand is asked for (a timer, nothing more)

---Smart Trader said something changed. Runs inside Smart Trader's own handlers: a flag and a
---timer, nothing more (the sweep runs in the add-on's own steps, Place.Sweep).
---@param reason any "scan", "flip", "clear", or "kiosk" (one guild's kiosk looked at: `guildId` says which)
---@param guildId any
local function OnChange(reason, guildId)
    changed = true
    SweepAfterChange(reason == "kiosk" and type(guildId) == "number" and guildId or nil)
end

---@return table|nil Smart Trader's API, version 1 or later; nil where it is not installed, has no API (2.1.91) or no VERSION of 1 or more
local function Api()
    local addOn = rawget(_G, "SmartTrader")
    local api = type(addOn) == "table" and addOn.API or nil
    if type(api) == "table" and type(api.VERSION) == "number" and api.VERSION >= 1 then
        return api
    end
    return nil
end

---Register the callback with this API, once.
---@param api table
local function Register(api)
    if api ~= registeredWith then
        registeredWith = api
        if type(api.RegisterCallback) == "function" then
            pcall(api.RegisterCallback, Place.CALLBACK_KEY, OnChange)
        end
    end
end

local function LetGo()
    for guildId in pairs(keptWhere) do
        keptWhere[guildId], keptUntil[guildId], keptStand[guildId] = nil, nil, nil
    end
    for guildId in pairs(unknownAt) do
        unknownAt[guildId] = nil
    end
    changed = false
end

---@param fn any the API's GetGuildById or GetGuildByName
---@param key any the id or the name
---@return table|nil the record, in `scratch`
local function Ask(fn, key)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, record = pcall(fn, key, scratch)
    if not ok then
        if not erred then
            erred = true
            GSL.Log("place: Smart Trader's API erred (once logged): %s", tostring(record))
        end
        return nil
    end
    return type(record) == "table" and record or nil
end

---Where a guild's trader stands this week, as Smart Trader answers it.
---@param guildId integer
---@param guildName string|nil the guild's name, asked where Smart Trader holds no guild under the id
---@return string|nil where "Mournhold, Deshaan", "Suport", "Bleakrock Isle" (ScanUtils.Where of its city and zone); nil where it is not known
---@return string|nil stand its city and zone as the stands save them, and the trader's name where Smart Trader gives it, "Mournhold/Deshaan/Ghatrugh"; nil where neither is known
---@return integer|nil validUntil the end of the trader week the answer holds for (Smart Trader's validUntil), where it says one
local function Read(guildId, guildName)
    local api = Api()
    if not api then
        return nil
    end
    Register(api)
    if changed or api ~= keptFrom then
        LetGo()
        keptFrom = api
    end
    local now = GetTimeStamp()
    local where = keptWhere[guildId]
    if where ~= nil then
        if now < keptUntil[guildId] then
            return where or nil, keptStand[guildId], keptUntil[guildId]
        end
        keptWhere[guildId], keptUntil[guildId], keptStand[guildId] = nil, nil, nil
    end
    local frame = GetFrameTimeMilliseconds()
    if unknownAt[guildId] == frame then
        return nil
    end
    local record = Ask(api.GetGuildById, guildId)
    if not record and type(guildName) == "string" and guildName ~= "" then
        record = Ask(api.GetGuildByName, guildName)
    end
    local known = record ~= nil and record.traderKnown == true
    where = known and ScanUtils.Where(record.city, record.zone) or nil
    -- The kiosk: the trader's name as Smart Trader gives it, only from its answer for this guild.
    local trader = known and type(record.traderName) == "string" and record.traderName ~= "" and record.traderName or nil
    local stand = (where or trader) and (type(record.city) == "string" and record.city or "") .. "/" .. (type(record.zone) == "string" and record.zone or "")
        .. (trader and "/" .. trader or "") or nil
    local validUntil = record and record.validUntil
    if stand and type(validUntil) == "number" then
        if now < validUntil then
            keptWhere[guildId], keptUntil[guildId], keptStand[guildId] = where or false, validUntil, stand
            return where, stand, validUntil
        end
    elseif stand then
        return where, stand
    end
    unknownAt[guildId] = frame
    return nil
end

function Place.Of(guildId, guildName)
    return (Read(guildId, guildName))
end

-- ---------------------------------------------------------------- the stands
local MAX_STANDS = 13       -- a guild's newest stands kept (a quarter of a year of weekly moves)
local WEEK = 7 * 86400      -- a trader week, flip to flip
local whereOf = {}          -- [place number] = its ScanUtils.Where text, or false: made once a place is read
local kioskOf = {}          -- [place number] = the trader's name saved with it, or false (a place saved without one)
local whereFrom = nil       -- the list of places whereOf was made from (a Forget or a load makes another)
local numberOf = {}         -- [place text] = its number: made once a list of places is written to
local numberFrom = nil      -- the list of places numberOf was made from

---@param stand string "city/zone" or "city/zone/trader"
---@return boolean the stand names its kiosk (a third part)
local function HasKiosk(stand)
    local first = string.find(stand, "/", 1, true)
    return first ~= nil and string.find(stand, "/", first + 1, true) ~= nil
end

---@param places string[]
---@param stand string
---@return integer|nil its number in the list
local function NumberOf(places, stand)
    if places ~= numberFrom then
        for text in pairs(numberOf) do
            numberOf[text] = nil
        end
        for index = 1, #places do
            if numberOf[places[index]] == nil then
                numberOf[places[index]] = index
            end
        end
        numberFrom = places
    end
    return numberOf[stand]
end

---Note where a guild's trader stands now, as Smart Trader answers it, where that differs from
---the guild's newest stand. Called when a scan of the trader is kept (ScanActions' Finish), and
---for every guild by the sweep (Place.Sweep). The kiosk is saved with the place where Smart
---Trader names the trader; an answer with no trader's name at the place of the newest stand,
---which names its kiosk, notes nothing (the kiosk on record stays the newest).
---@param guildId integer
---@param guildName string|nil
---@param time integer the scan's time, or the sweep's: seconds since 1970 (the stand is noted from the week's flip where that is earlier, above)
---@return boolean noted
---@return string|nil stand this week's, as saved ("Mournhold/Deshaan/Ghatrugh"), whether noted now or before; nil where Smart Trader does not know it
function Place.NoteStand(guildId, guildName, time)
    if type(guildId) ~= "number" or type(time) ~= "number" then
        return false, nil
    end
    local _, stand, validUntil = Read(guildId, guildName)
    if not stand then
        return false, nil
    end
    local stands = GSL.Store.Stands(true)
    local places = stands.places
    local place = NumberOf(places, stand)
    local text = stands.guilds[guildId] or ""
    local newest = tonumber(string.match(text, "(%d+);$"))
    if place and newest == place then
        return false, stand
    end
    local newestStand = newest and places[newest]
    if type(newestStand) == "string" and not HasKiosk(stand) and string.sub(newestStand, 1, #stand + 1) == stand .. "/" then
        return false, newestStand
    end
    if not place then
        place = #places + 1
        places[place] = stand
        numberOf[stand] = place
    end
    -- Since when: Smart Trader's answer holds for its whole trader week, so the stand is noted from
    -- that week's flip (its validUntil less a week) where the time given is later, so that a scan
    -- or a sale earlier in the week reads it; never before the guild's newest stand (newest last).
    local since = math.floor(time)
    if type(validUntil) == "number" and validUntil - WEEK < since then
        since = math.floor(validUntil - WEEK)
    end
    local newestSince = tonumber(string.match(text, "(%d+),%d+;$"))
    if newestSince and newestSince > since then
        since = newestSince
    end
    text = text .. string.format("%d,%d;", since, place)
    local _, count = string.gsub(text, ";", ";")
    for _ = MAX_STANDS + 1, count do
        text = string.sub(text, string.find(text, ";", 1, true) + 1)
    end
    stands.guilds[guildId] = text
    return true, stand
end

---@param places string[]
---@param place integer
---@return string|nil where
---@return string|nil kiosk the trader's name saved with the place; nil for a place saved without one
local function WhereOf(places, place)
    if places ~= whereFrom then
        for index in pairs(whereOf) do
            whereOf[index] = nil
        end
        for index in pairs(kioskOf) do
            kioskOf[index] = nil
        end
        whereFrom = places
    end
    local where = whereOf[place]
    if where == nil then
        -- "city/zone" (saved before the kiosks) or "city/zone/trader".
        local city, zone, kiosk = string.match(tostring(places[place] or ""), "^([^/]*)/([^/]*)/?(.*)$")
        where = city and ScanUtils.Where(city, zone) or false
        whereOf[place] = where
        kioskOf[place] = kiosk ~= nil and kiosk ~= "" and kiosk or false
    end
    return where or nil, kioskOf[place] or nil
end

---Where a guild's trader stood at a time: the newest stand noted at or before it. Reads the saved
---text byte by byte: no table and no text is made a call.
---@param guildId integer
---@param time integer seconds since 1970
---@return string|nil where "Mournhold, Deshaan" (as Place.Of words it); nil where none was noted by then
---@return integer|nil since when that stand was noted
---@return string|nil kiosk the trader's name, where it was saved with the stand; nil where it is not known
function Place.StandAt(guildId, time)
    local stands = GSL.Store.Stands()
    local text = stands and stands.guilds[guildId]
    if type(text) ~= "string" or type(time) ~= "number" then
        return nil
    end
    local best, bestSince, number, since = nil, nil, 0, 0
    for at = 1, #text do
        local byte = string.byte(text, at)
        if byte == 44 then          -- ","
            since, number = number, 0
        elseif byte == 59 then      -- ";"
            if since > time then
                break
            end
            best, bestSince, number = number, since, 0
        else
            number = number * 10 + byte - 48
        end
    end
    if not best then
        return nil
    end
    local where, kiosk = WhereOf(stands.places, best)
    if not where and not kiosk then
        return nil
    end
    return where, bestSince, kiosk
end

-- ---------------------------------------------------------------- the sweep: every guild's stand at once
-- James, 2026-12-08 about 01:00 (the top of this file): the kiosks stored "before they all flip
-- locations". Smart Trader learns this week's trader of every guild it finds in the Guild Finder
-- (its scan after each trader flip), so the stand of each is noted here with no visit: every guild
-- Smart Trader holds (its API's NextGuildId walk), then every guild the add-on holds scans or gone
-- listings of that Smart Trader does not hold (asked by name too, as Place.Of asks). Measured on
-- the real API over a real Guild Finder scan (PS4, 257 guilds, each with a trader): about 22 KB of
-- saved variables the first week, a place for each kiosk and an entry a guild, and about 15 bytes
-- a guild for each week after (a kiosk's place is saved once). One rule for every guild: noted
-- only from Smart Trader's answer for that guild, never where the player stands.
--
-- When: 30 s after the world is entered (Smart Trader has loaded its data by then), and 2 s after
-- each of Smart Trader's callbacks (its scan ended, the week's clearing: every guild; a kiosk
-- looked at: that guild alone). In the add-on's own queue (QueryActions), SWEEP_PER_STEP guilds a
-- step at most and never past the step's deadline, and not at all while a scan runs, the Market's
-- index is being built or put right, or Smart Trader scans the Guild Finder: then it waits and
-- goes on from where it stood. One log line when a sweep of every guild has run (a load's always;
-- after a callback, where it noted something). Measured (the real API over that scan, luajit with
-- the JIT off): 0.0075 ms a guild, 0.24 ms the first step (Smart Trader builds its name index on
-- the first question); at console speed (x13) about 0.1 ms a guild, so a step of 16 about 1.6 ms
-- and the first about 4 ms; the step's deadline (the queue's 4 ms) ends a step sooner where it is reached.
Place.SWEEP_PER_STEP = 16
local SWEEP_AFTER_ARRIVAL_MS = 30000
local SWEEP_AFTER_CHANGE_MS = 2000
local SWEEP_RETRY_MS = 5000
local SMART_SCAN_WAIT_MS = 600000   -- Smart Trader's own Guild Finder scan is waited for this long at most

local sweep = nil           -- the sweep under way: its cursor and counts
local sweepJob = nil        -- its job on the queue, until its Done
local sweepDue = false      -- a look is scheduled
local sweepAgain = false    -- asked for while one was under way: another follows it
local sweepLoad = false     -- the next sweep is a load's: it says its line whatever it noted
local sweepFull = false     -- the next sweep looks at every guild (a load, a scan of Smart Trader's, the week's clearing)
local sweepOnly = {}        -- [guildId] = true: kiosks looked at (Smart Trader's "kiosk" callback): those guilds alone
local smartScanSinceMs = nil -- since when Smart Trader's own scan has held the sweep back

---@return boolean open nothing of the sweep runs while a scan runs or the Market's index is being built or put right
local function SweepOpen()
    -- Smart Trader scanning the Guild Finder writes its guilds as the sweep would walk them: wait
    -- for its end (its "scan" callback asks for a sweep), SMART_SCAN_WAIT_MS at most.
    local api = Api()
    local ok, scanning = false, false
    if api and type(api.IsScanning) == "function" then
        ok, scanning = pcall(api.IsScanning)
    end
    if ok and scanning == true then
        local nowMs = GetGameTimeMilliseconds()
        smartScanSinceMs = smartScanSinceMs or nowMs
        if nowMs - smartScanSinceMs < SMART_SCAN_WAIT_MS then
            return false
        end
    else
        smartScanSinceMs = nil
    end
    local Scan, Deals, Finder = GSL.Scan, GSL.Deals, GSL.Finder
    if Scan and Scan.IsScanning and Scan.IsScanning() then
        return false
    end
    if Deals and Deals.IsTurning and Deals.IsTurning() then
        return false
    end
    if Finder and Finder.Busy and Finder.Busy() then
        return false
    end
    return true
end

---@return integer bytes about what the stands take in saved variables (each text and its key and marks)
---@return integer places
---@return integer guilds
local function StandsBytes()
    local stands = GSL.Store.Stands()
    if not stands then
        return 0, 0, 0
    end
    local bytes, guilds = 0, 0
    for index = 1, #stands.places do
        bytes = bytes + #stands.places[index] + 12
    end
    for _, text in pairs(stands.guilds) do
        bytes, guilds = bytes + #text + 20, guilds + 1
    end
    return bytes, #stands.places, guilds
end

---@return table a sweep begun: Smart Trader's state, its walk's cursor, the counts
local function NewSweep()
    local api = Api()
    local state = "absent"
    if api then
        Register(api)
        local ok, ready = false, false
        if type(api.IsReady) == "function" then
            ok, ready = pcall(api.IsReady)
        end
        state = (ok and ready == true) and "ready" or "unready"
    end
    local s = { api = api, state = state, load = sweepLoad, full = sweepFull, seen = {}, onRecord = 0, withKiosk = 0, noted = 0, noKiosk = 0 }
    if sweepFull then
        s.phase = state == "ready" and "smart" or "own"
    else
        -- Kiosks looked at: those guilds alone, in the order of their ids.
        s.phase, s.only, s.at = "only", {}, 0
        for guildId in pairs(sweepOnly) do
            s.only[#s.only + 1] = guildId
        end
        table.sort(s.only)
    end
    for guildId in pairs(sweepOnly) do
        sweepOnly[guildId] = nil
    end
    sweepLoad, sweepFull = false, false
    return s
end

---Note one guild's stand and count it.
---@param s table the sweep
---@param guildId integer
---@param guildName string|nil
local function SweepOne(s, guildId, guildName)
    s.seen[guildId] = true
    if s.state ~= "ready" then
        s.noKiosk = s.noKiosk + 1   -- (Smart Trader absent, older than its API, or its data not loaded: nothing asked, nothing noted)
        return
    end
    local ok, noted, stand = pcall(Place.NoteStand, guildId, guildName, GetTimeStamp())
    if not ok then
        GSL.SafeCall("KioskNote", error, noted, 0)
        noted, stand = false, nil
    end
    if noted then
        s.noted = s.noted + 1
    end
    if stand then
        s.onRecord = s.onRecord + 1
    end
    if stand and HasKiosk(stand) then
        s.withKiosk = s.withKiosk + 1
    else
        s.noKiosk = s.noKiosk + 1
    end
end

---The sweep's next guild: Smart Trader's walk, then the add-on's own guilds it did not hold.
---@param s table
---@return integer|nil guildId nil once every guild has been looked at
---@return string|nil guildName
local function SweepNext(s)
    if s.phase == "only" then
        s.at = s.at + 1
        local guildId = s.only[s.at]
        if guildId then
            return guildId, nil
        end
        s.phase = "done"
    end
    if s.phase == "smart" then
        local ok, guildId = pcall(s.api.NextGuildId, s.cursor)
        if ok and type(guildId) == "number" then
            s.cursor = guildId
            return guildId, nil
        end
        s.phase, s.cursor = "own", nil
    end
    if s.phase == "own" then
        if not s.own then
            -- The add-on's own guilds (a few hundred numbers at most), listed once: the traders it holds scans of, then gone listings of.
            s.own, s.ownNames, s.at = {}, {}, 0
            for _, held in ipairs({ GSL.Store.Traders(), GSL.Store.Gone().traders }) do
                for guildId, record in pairs(held) do
                    if type(guildId) == "number" and not s.seen[guildId] then
                        s.seen[guildId] = true
                        s.own[#s.own + 1] = guildId
                        s.ownNames[#s.own] = type(record) == "table" and type(record.name) == "string" and record.name or false
                    end
                end
            end
        end
        s.at = s.at + 1
        local guildId = s.own[s.at]
        if guildId then
            return guildId, s.ownNames[s.at] or nil
        end
        s.phase = "done"
    end
    return nil, nil
end

---The sweep's line, in plain words.
---@param s table
local function SweepSay(s)
    local bytes, places, guilds = StandsBytes()
    local why = ""
    if s.state == "absent" then
        why = " (Smart Trader is not installed, or is older than 2.2.0)"
    elseif s.state == "unready" then
        why = " (Smart Trader's data is not loaded yet)"
    end
    GSL.Log("kiosks: this trader week's stand on record for %d guild(s), %d of them with the trader's name (the kiosk), %d noted just now; Smart Trader knew no kiosk for %d guild(s)%s; the stands take about %.1f KB of saved variables (%d guild(s), %d place(s))",
        s.onRecord, s.withKiosk, s.noted, s.noKiosk, why, bytes / 1024, guilds, places)
end

local SweepKick       -- below

---@param ms integer
local function SweepLater(ms)
    if not sweepDue then
        sweepDue = true
        zo_callLater(GSL.Guard("KioskSweep", SweepKick), ms)
    end
end

---@param job table
---@param deadlineMs integer
---@return boolean finished
local function SweepStep(job, deadlineMs)
    if not SweepOpen() then
        job.held = true     -- (a scan begun, or the Market's index, since it was enqueued: it waits, its cursor kept)
        return true
    end
    local s = sweep
    for _ = 1, Place.SWEEP_PER_STEP do
        local guildId, guildName = SweepNext(s)
        if not guildId then
            sweep = nil
            if s.full and (s.load or s.noted > 0) then
                SweepSay(s)
            end
            return true
        end
        SweepOne(s, guildId, guildName)
        if GetGameTimeMilliseconds() >= deadlineMs then
            break
        end
    end
    return false
end

---@param job table
---@param failed boolean it threw (its error is in the log, GSL.SafeCall) or was dropped
local function SweepDone(job, failed)
    sweepJob = nil
    if failed and not job.held then
        sweep = nil         -- (a step that threw is not run again and again: the next callback or load begins anew)
    end
    if sweep then
        SweepLater(SWEEP_RETRY_MS)      -- held, or dropped: it goes on from where it stood
    elseif sweepAgain then
        sweepAgain = false
        SweepLater(SWEEP_AFTER_CHANGE_MS)
    end
end

SweepKick = function()
    sweepDue = false
    if sweepJob then
        return
    end
    if not SweepOpen() then
        SweepLater(SWEEP_RETRY_MS)
        return
    end
    if not sweep then
        if not (sweepFull or next(sweepOnly) ~= nil) then
            return
        end
        sweep = NewSweep()
    end
    -- (`quiet`: the bar along the top edge does not follow it, ProgressActions: nothing shown changes.)
    sweepJob = GSL.Query.Enqueue({ label = "kiosks", quiet = true, Step = SweepStep, Done = SweepDone })
end

---@param guildId integer|nil the guild whose kiosk was looked at; nil: every guild
SweepAfterChange = function(guildId)
    if guildId then
        sweepOnly[guildId] = true
    else
        sweepFull = true
    end
    if sweep or sweepJob then
        sweepAgain = true
    else
        SweepLater(SWEEP_AFTER_CHANGE_MS)
    end
end

---A load's sweep of every guild's stand (the arrival's, 30 s after the world is entered): it says its line whatever it noted.
function Place.Sweep()
    sweepLoad, sweepFull = true, true
    if sweep or sweepJob then
        sweepAgain = true
    else
        SweepLater(0)
    end
end

if rawget(_G, "EVENT_PLAYER_ACTIVATED") and rawget(_G, "EVENT_MANAGER") then
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Kiosks", EVENT_PLAYER_ACTIVATED, GSL.Guard("KioskArrival", function()
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_Kiosks", EVENT_PLAYER_ACTIVATED)
        sweepLoad, sweepFull = true, true
        SweepLater(SWEEP_AFTER_ARRIVAL_MS)
    end))
end

GSL.Place = Place
