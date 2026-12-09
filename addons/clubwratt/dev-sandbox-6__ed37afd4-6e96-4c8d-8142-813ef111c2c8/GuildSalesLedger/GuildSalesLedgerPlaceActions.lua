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
-- gone listings of, in the add-on's own steps. Shown from gsl-scansview: a scan row's words of where
-- its trader stands this week, and the Scans' small table Here (below, "this trader week's stand").
local GSL = GuildSalesLedger
local ScanUtils = GSL.ScanUtils

local Place = {}

Place.CALLBACK_KEY = "GuildSalesLedger"

local scratch = {}          -- the one table Smart Trader fills (its `into`): no table is made a question
local keptWhere = {}        -- [guildId] = the place Smart Trader answered, "Mournhold, Deshaan"
local keptStand = {}        -- [guildId] = the same as saved with the stands, "Mournhold/Deshaan"
local keptUntil = {}        -- [guildId] = until when it holds (the answer's validUntil)
local keptZoneId = {}       -- [guildId] = the zone's id Smart Trader answered with it (its record's zoneId), or false
local keptMapId = {}        -- [guildId] = the map its trader's pin lies on, as Smart Trader answered it (its record's mapId), or false
local keptName = {}         -- [guildId] = the guild's name as Smart Trader holds it (its record's guildName), or false
local keptSince = {}        -- [guildId] = when the answer's trader week began by Smart Trader: its gatheredAt, else its validUntil less a week
local staleSince = {}       -- [guildId] = the same, of an answer left out as last week's by the game's turnover (the gate's R3)
local smartWeekStart = nil  -- when Smart Trader's own week began (its answers' validUntil less a week), as last answered
local ST_WEEK = 7 * 86400   -- a trader week (WEEK, below, the same)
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

local letGoes = 0            -- how many times Smart Trader's answers were let go (LetGo): Place.Warm's memos are made over one generation
-- The last good answers (the gate's R1): a callback of Smart Trader's lets its answers go, and they are asked again in
-- the add-on's steps (Place.Warm); until that re-warm ends, the answers let go stand in for those not asked yet, so a
-- line read in between (a scan's end) counts the same traders, never a trader of no map in their place.
-- An answer let go stays where it is, in the kept tables, with its keptWhere gone: that is what marks it held (keptWhere
-- is set with every answer read this generation, Read). Read writes the answer asked again over it, in place. (Fix-gate-2
-- N5, 2026-12-08: from the fix round to 083e0d91 the answers let go were swapped into six tables of their own, and the
-- first callback of a UI load swapped in six tables never grown, which grew again: 96.8 KB a re-warm against 25.1.)
local held = false          -- answers let go are held (a re-warm is to come)

---The re-warm ended: the answers let go and not asked again (Smart Trader no longer knows them) go.
local function LetHeldGo()
    if held then
        for guildId in pairs(keptStand) do
            if keptWhere[guildId] == nil then
                keptUntil[guildId], keptStand[guildId], keptZoneId[guildId] = nil, nil, nil
                keptMapId[guildId], keptName[guildId], keptSince[guildId] = nil, nil, nil
            end
        end
    end
    held = false
end

local function LetGo()
    letGoes = letGoes + 1
    held = true
    for guildId in pairs(keptWhere) do
        keptWhere[guildId] = nil
    end
    for guildId in pairs(staleSince) do
        staleSince[guildId] = nil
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

---@return table|nil Smart Trader's API, its answers kept let go where a callback came or the API is another
local function Current()
    local api = Api()
    if not api then
        return nil
    end
    Register(api)
    if changed or api ~= keptFrom then
        LetGo()
        keptFrom = api
    end
    return api
end

---Where a guild's trader stands this week, as Smart Trader answers it.
---@param guildId integer
---@param guildName string|nil the guild's name, asked where Smart Trader holds no guild under the id
---@return string|nil where "Mournhold, Deshaan", "Suport", "Bleakrock Isle" (ScanUtils.Where of its city and zone); nil where it is not known
---@return string|nil stand its city and zone as the stands save them, and the trader's name where Smart Trader gives it, "Mournhold/Deshaan/Ghatrugh"; nil where neither is known
---@return integer|nil validUntil the end of the trader week the answer holds for (Smart Trader's validUntil), where it says one
---@return integer|nil zoneId the zone's id with the answer (Smart Trader's record's zoneId: the game's id of the zone its map is in), where it gives one
local function Read(guildId, guildName)
    local api = Current()
    if not api then
        return nil
    end
    local now = GetTimeStamp()
    local where = keptWhere[guildId]
    if where ~= nil then
        if now < keptUntil[guildId] and keptSince[guildId] >= Place.WeekStart(now) then
            return where or nil, keptStand[guildId], keptUntil[guildId], keptZoneId[guildId] or nil
        end
        keptWhere[guildId], keptUntil[guildId], keptStand[guildId], keptZoneId[guildId] = nil, nil, nil, nil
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
    local zoneId = stand and type(record.zoneId) == "number" and record.zoneId > 0 and record.zoneId or nil
    -- The gate's R3: Smart Trader judges its week by its own rule (Tuesday 19:00 UTC, its validUntil the coming flip); the
    -- add-on by the game's turnover (Place.WeekStart). An answer is this week's where it was gathered at or after the
    -- game's turnover (its gatheredAt, Smart Trader's GetTimeStamp of the kiosk or Guild Finder reading); one of no
    -- gatheredAt (Smart Trader 2.1.91's entries) where Smart Trader's own week began no earlier than the game's. Any
    -- other is last week's: never here, never counted, never Next (James, 2026-12-08: "there's a trader that was here
    -- last week, but it's no longer here this week, so it shouldn't be showing up as 'here' anymore.").
    local since = record and (type(record.gatheredAt) == "number" and record.gatheredAt or (type(validUntil) == "number" and validUntil - ST_WEEK)) or nil
    if stand and type(validUntil) == "number" then
        smartWeekStart = validUntil - ST_WEEK
    end
    if stand and not (since and since >= Place.WeekStart(now)) then
        staleSince[guildId] = since or 0
        unknownAt[guildId] = frame
        return nil
    end
    if stand and type(validUntil) == "number" then
        if now < validUntil then
            keptWhere[guildId], keptUntil[guildId], keptStand[guildId], keptZoneId[guildId] = where or false, validUntil, stand, zoneId or false
            keptSince[guildId] = since
            -- (gsl-scans2: the map its pin lies on, which tells the city by id, and the guild's name, for its row of the Scans.)
            keptMapId[guildId] = type(record.mapId) == "number" and record.mapId > 0 and record.mapId or false
            keptName[guildId] = type(record.guildName) == "string" and record.guildName ~= "" and record.guildName or false
            return where, stand, validUntil, zoneId
        end
    elseif stand then
        return where, stand, nil, zoneId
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

local PastNote, PastBehind  -- below (the weeks before this one: a sweep's place of a guild; a turnover not yet moved in)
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
    local past = nil
    if sweepLoad or PastBehind(GetTimeStamp()) then
        -- (The weeks before this one: the load's work, or a turnover's while he plays, ahead of this sweep's places of
        -- this week, in this sweep's own steps (SweepStep; fix-gate-2 S2). gsl-scans2, 2026-12-08.)
        local ok, job = pcall(Place.PastBegin, GetTimeStamp(), sweepLoad)
        if ok then
            past = job
        else
            GSL.SafeCall("PastLoad", error, job, 0)
        end
    end
    local s = { api = api, state = state, load = sweepLoad, full = sweepFull, seen = {}, onRecord = 0, withKiosk = 0, noted = 0, noKiosk = 0, past = past }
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
        PastNote(guildId, stand, GetTimeStamp())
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
    if s.past then
        -- (The record's work first, a step of it a step of the sweep: within the queue's budget, never a frame of its own.)
        local ok, finished = pcall(Place.PastStep, s.past)
        if not ok then
            GSL.SafeCall("PastLoad", error, finished, 0)
        end
        if not ok or finished then
            s.past = nil
        end
        return false
    end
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

-- ---------------------------------------------------------------- this trader week's stand, and the traders here (gsl-scansview)
-- James, 2026-12-08: "When I'm looking at previous scans, I'm seeing that I scanned one 12 hours ago, and I see the city
-- that it was in, but I can't easily tell from there where that guild currently is (where to go to scan it now, if it
-- exists)." and "if I hover it, maybe the tooltip can say where it currently is if we know." And: "When I'm in a specific
-- district, or pretty much when I'm looking at scans, I need to know which of the traders around me are not
-- full-scanned." So a guild's trader is on record as standing somewhere this trader week where Smart Trader answers this
-- week's stand for it (Read: its traderKnown answer, which holds until its validUntil), or, where it does not, where the
-- guild's newest stand kept was noted this trader week (its `since`, the week's flip or later, is within the last 7
-- days: a stand of last week has the last flip's, over 7 days back). Nothing else: never where the player stands, never
-- a stand of an earlier week. A guild that kept its kiosk over the flip has no new stand noted (NoteStand notes a change
-- only), so without Smart Trader's answer it is not on record this week.

local MEMO_MOST = 4000     -- the texts a memo of this part keeps at most before it is let go whole (below)

---@param text any
---@return string the text as two names are compared by: no grammar marks ("^N,in"), upper case, a leading "THE " dropped
function Place.Key(text)
    if type(text) ~= "string" then
        return ""
    end
    -- (A name can carry the game's grammar marks after a caret, "Mournhold^N,in": cut there, as ScanUtils.Where does.)
    local key = string.upper((string.gsub(string.gsub(string.gsub(text, "%^.*$", ""), "^%s+", ""), "%s+$", "")))
    if string.sub(key, 1, 4) == "THE " then
        key = string.sub(key, 5)
    end
    return key
end

-- A stand's parts, by its text ("city/zone" or "city/zone/trader"): made once a stand, read as the Scans are read.
local partsOf, partsKept = {}, 0      -- [stand text] = { city = string|nil, zone = string|nil, kiosk = string|nil }
local NO_PARTS = {}

---@param stand string "city/zone" or "city/zone/trader"
---@return table { city, zone, kiosk } (each nil where the stand has none); the one table for that text, never changed
local function PartsOf(stand)
    local parts = partsOf[stand]
    if parts == nil then
        local city, zone, kiosk = string.match(stand, "^([^/]*)/([^/]*)/?(.*)$")
        parts = city and { city = city ~= "" and city or nil, zone = zone ~= "" and zone or nil, kiosk = kiosk ~= "" and kiosk or nil } or NO_PARTS
        if partsKept >= MEMO_MOST then
            partsOf, partsKept = {}, 0
        end
        partsOf[stand], partsKept = parts, partsKept + 1
    end
    return parts
end

-- A guild's newest stand kept, by its stands' text ("since,place;" newest last; a text is the same string while the
-- guild's stands stand): since when and the place's number.
local newestSince, newestPlace, newests = {}, {}, 0

---@param text string
---@return integer|nil since
---@return integer|nil place
local function NewestOf(text)
    local place = newestPlace[text]
    if place == nil then
        local since, number = string.match(text, "(%d+),(%d+);$")
        if newests >= MEMO_MOST then
            newestSince, newestPlace, newests = {}, {}, 0
        end
        newestSince[text], newestPlace[text], newests = tonumber(since) or false, tonumber(number) or false, newests + 1
        place = newestPlace[text]
    end
    return newestSince[text] or nil, place or nil
end

-- ---------------------------------------------------------------- when this trader week began (gsl-scans2, part 9)
-- James, 2026-12-08 about 17:44, on 0.54.3: "I'm also seeing in the "here" pinned scans that there's a trader that was
-- here last week, but it's no longer here this week, so it shouldn't be showing up as "here" anymore." Through 0.54.4 a
-- stand kept counted as this week's where it was noted within the last 7 days (`since > now - WEEK`): on the day of the
-- turnover, with Smart Trader switched off, every stand noted since last Tuesday read as this week's. Now this week is
-- from the week's turnover, worked out from the game where it says (GetGuildKioskCycleTimes: its first figure is when
-- the kiosks next go, the coming turnover; the week began a week before it), else from the known turnover: Tuesday
-- 19:00 UTC on the NA megaserver, 14:00 UTC on the EU one (Smart Trader's GuildUtils.GetNextTraderFlipTime, the same
-- rule). The game's figure is read as a time stamp where it lies within the coming week and a day, as seconds to go
-- where it is a smaller positive number; anything else falls to the rule. Not seen on a console: the log's Scans line
-- says which source gave it.
local weekAt, weekStart, weekHow = nil, nil, nil       -- the second it was worked out at, the start, by what

---@param now integer
---@return integer start when this trader week began (seconds since 1970)
---@return string how "GetGuildKioskCycleTimes" or "Tuesday 19:00 UTC (NA)" / "Tuesday 14:00 UTC (EU)"
function Place.WeekStart(now)
    if weekAt == now then
        return weekStart, weekHow
    end
    local coming = nil
    local ask = rawget(_G, "GetGuildKioskCycleTimes")
    if type(ask) == "function" then
        local ok, despawn = pcall(ask)
        if ok and type(despawn) == "number" and despawn > 0 then
            if despawn > now and despawn <= now + WEEK + 86400 then
                coming = despawn
            elseif despawn <= WEEK + 86400 then
                coming = now + despawn
            end
        end
    end
    local how = "GetGuildKioskCycleTimes"
    if not coming then
        local world = rawget(_G, "GetWorldName")
        local ok, name = false, nil
        if type(world) == "function" then
            ok, name = pcall(world)
        end
        local eu = ok and type(name) == "string" and string.find(name, "EU", 1, true) ~= nil
        local flipAt = eu and 14 * 3600 or 19 * 3600
        how = eu and "Tuesday 14:00 UTC (EU)" or "Tuesday 19:00 UTC (NA)"
        -- (1970-01-01 was a Thursday: day 0 of the epoch's weeks is Thursday, Tuesday is its day 5.)
        local day = math.floor(now / 86400)
        local tuesday = day - ((day - 5) % 7)
        coming = tuesday * 86400 + flipAt
        if coming <= now then
            coming = coming + WEEK
        end
    end
    weekAt, weekStart, weekHow = now, coming - WEEK, how
    return weekStart, weekHow
end

---@param guildId integer
---@param now integer
---@return string|nil the guild's newest stand kept, where it was noted this trader week (Place.WeekStart or later)
---@return string|nil last the guild's newest stand kept, where it was noted last trader week instead
local function KeptThisWeek(guildId, now)
    local stands = GSL.Store.Stands()
    local text = stands and stands.guilds[guildId]
    if type(text) ~= "string" then
        return nil, nil
    end
    local since, place = NewestOf(text)
    local stand = place and stands.places[place]
    if not (since and type(stand) == "string") then
        return nil, nil
    end
    local start = Place.WeekStart(now)
    if since >= start then
        return stand, nil
    elseif since >= start - WEEK then
        return nil, stand
    end
    return nil, nil
end

---Where a guild's trader stands this trader week, where that is on record (above).
---@param guildId integer
---@param now integer
---@param guildName string|nil asked of Smart Trader where it holds no guild under the id
---@return string|nil city
---@return string|nil zone
---@return string|nil kiosk the trader's name
---@return integer|nil zoneId the zone's id, where Smart Trader's answer gives one (a stand kept holds names only)
---@return integer|nil mapId the map its pin lies on, where Smart Trader's answer gives one
function Place.ThisWeek(guildId, now, guildName)
    local _, stand, _, zoneId = Read(guildId, guildName)
    local mapId = stand and keptWhere[guildId] ~= nil and keptMapId[guildId] or nil     -- (an answer of this generation's: N5)
    if not stand then
        stand, zoneId = KeptThisWeek(guildId, now), nil
    end
    if not stand then
        return nil
    end
    local parts = PartsOf(stand)
    return parts.city, parts.zone, parts.kiosk, zoneId, mapId or nil
end

---Where a guild's trader stood last trader week, where its newest stand kept is last week's and nothing is on record
---this week (part 9: read as where it stood, never as where it is).
---@param guildId integer
---@param now integer
---@param guildName string|nil
---@return string|nil city
---@return string|nil zone
function Place.LastWeek(guildId, now, guildName)
    local _, stand = Read(guildId, guildName)
    if stand then
        return nil, nil
    end
    local thisWeek, last = KeptThisWeek(guildId, now)
    if thisWeek or not last then
        return nil, nil
    end
    local parts = PartsOf(last)
    return parts.city, parts.zone
end

---Where a guild's trader stands this trader week, in a word for the Scans' Where: its city, else what Smart Trader calls
---its place (a zone, for a trader in the wild). James, 2026-12-08 about 17:36: "I don't need to know the name of the
---actual kiosk because I have the Smart Trader add-on installed, which is a dependency, and it replaces their name
---anyway." (Through 0.54.4 "Mournhold, Deshaan", Place.Of's words.)
---@param guildId integer
---@param now integer
---@param guildName string|nil
---@return string|nil "Mournhold", "Bleakrock Isle"; nil where none is on record this week
function Place.Short(guildId, now, guildName)
    local city, zone = Place.ThisWeek(guildId, now, guildName)
    if city or zone then
        return city or zone
    end
    -- (Part 9: a stand of last week reads as such, never as where the trader is.)
    city, zone = Place.LastWeek(guildId, now, guildName)
    local where = city or zone
    return where and (where .. " (last week)") or nil
end

---@param city string|nil
---@param zone string|nil
---@return string a scan row's words of it: "This week: Mournhold, Deshaan"; "No trader on record this week." (no kiosk's
---name: James, 2026-12-08 about 17:36, above)
function Place.StandWords(city, zone)
    if not (city or zone) then
        return "No trader on record this week."
    end
    return "This week: " .. (ScanUtils.Where(city or "", zone or "") or "")
end

local wordsOf, wordsKept = {}, 0      -- [stand text] = Place.StandWords of it (Place.WeekWords): made once a stand

---@param stand string
---@return string Place.StandWords of the stand, made once a stand (Place.Warm makes them ahead of the Scans' first reading)
local function WordsOfStand(stand)
    local words = wordsOf[stand]
    if not words then
        if wordsKept >= MEMO_MOST then
            wordsOf, wordsKept = {}, 0
        end
        local parts = PartsOf(stand)
        words = Place.StandWords(parts.city, parts.zone)
        wordsOf[stand], wordsKept = words, wordsKept + 1
    end
    return words
end

---A scan row's words of where its trader stands this trader week (Scan.Rows: each row's, as the Scans are read).
---@param guildId integer
---@param now integer
---@param guildName string|nil
---@return string "This week: Mournhold, Deshaan"; "No trader on record this week."
function Place.WeekWords(guildId, now, guildName)
    local _, stand = Read(guildId, guildName)
    local last = nil
    if not stand then
        stand, last = KeptThisWeek(guildId, now)
    end
    if not stand then
        if last then
            local parts = PartsOf(last)
            return "No trader on record this week. Last week: " .. (ScanUtils.Where(parts.city or "", parts.zone or "") or "") .. "."
        end
        return Place.StandWords(nil, nil)
    end
    return WordsOfStand(stand)
end

---Where the player stands, read from the game (asked when the Scans are read, a scan ends or a trader opens; never a frame).
---@return string|nil zone the zone's name (GetUnitZone)
---@return string|nil place the place's name (GetPlayerLocationName: a city where he is in one)
---@return integer|nil zoneId the zone's id (GetZoneId of GetUnitZoneIndex("player"), as the game's own zone stories ask it: zonestories_manager.lua:42)
function Place.PlayerZone()
    local function Ask(name, ...)
        local fn = rawget(_G, name)
        if type(fn) ~= "function" then
            return nil
        end
        local ok, text = pcall(fn, ...)
        text = ok and type(text) == "string" and string.gsub(text, "%^.*$", "") or nil
        return text ~= "" and text or nil
    end
    local zoneId = nil
    local indexOf, idOf = rawget(_G, "GetUnitZoneIndex"), rawget(_G, "GetZoneId")
    if type(indexOf) == "function" and type(idOf) == "function" then
        local ok, index = pcall(indexOf, "player")
        local okId, id = false, nil
        if ok and type(index) == "number" then
            okId, id = pcall(idOf, index)
        end
        zoneId = okId and type(id) == "number" and id > 0 and id or nil
    end
    return Ask("GetUnitZone", "player"), Ask("GetPlayerLocationName"), zoneId
end

-- Zones by their ids (the release gate's S2): a city's namesake in another zone is told apart by its zone's id, taken
-- at the top of its zones (GetParentZoneId: a delve or a city that is a zone of its own counts as the zone it lies in).
local topOf, topsKept = {}, 0      -- [zone id] = the id of the zone it lies in (itself where it has no parent)

---@param zoneId integer|nil
---@return integer|nil the id of the zone it lies in, itself at the top
local function TopZone(zoneId)
    if type(zoneId) ~= "number" then
        return nil
    end
    local top = topOf[zoneId]
    if top == nil then
        local parentOf = rawget(_G, "GetParentZoneId")
        local ok, parent = false, nil
        if type(parentOf) == "function" then
            ok, parent = pcall(parentOf, zoneId)
        end
        top = ok and type(parent) == "number" and parent > 0 and parent or zoneId
        if topsKept >= 400 then
            topOf, topsKept = {}, 0
        end
        topOf[zoneId], topsKept = top, topsKept + 1
    end
    return top
end

-- ---------------------------------------------------------------- the city he stands in (gsl-scans2)
-- James, 2026-12-08 about 17:36, on 0.54.3's Scans: "I don't necessarily care about the traders that aren't directly
-- around me. Right now, you're showing me traders that are in the Thieves Guild or somewhere else in the whole zone, but
-- I mostly mean the same district. The ones that are directly around me are usually the high-traffic traders I care
-- about." So here is the city he stands in, not the zone. What tells it most surely on a console:
--   the game: the world map's current map (GetCurrentMapId, GetMapInfoById: its name and type) where it is the map of
--   where he stands (DoesCurrentMapMatchMapForPlayerLocation; nothing here sets the map: SetMapToPlayerLocation would move
--   the world map under the player and fire its callbacks), a city's map being a subzone's (MAPTYPE_SUBZONE); else the
--   subzone's name the game gives (GetPlayerActiveSubzoneName: "Mournhold" in Mournhold, "" in the wild).
--   Smart Trader: each trader's `mapId`, the map its pin lies on (SmartTraderAPI.lua FillPlace: a city's own map, a
--   refuge's, or the zone's own where the pin is drawn there), and its `city`, an English name (" Outlaws Refuge" cut).
-- A trader is in his city by the map's id where both sides have one and the trader's map is not the zone's own (so
-- Mournhold's Outlaws Refuge, a map of its own that Smart Trader also calls Mournhold, is not Mournhold); by the city's
-- name otherwise, in the same zone where both have the zone's id. A city that cannot be told (in the wild, a delve's map
-- of no trader) pins nothing.
local mapNameOf, mapTypeOf, mapsKept = {}, {}, 0       -- [map id] = its name and type (GetMapInfoById), asked once a map
local keyOf, keysKept = {}, 0                           -- [a city's name] = Place.Key of it

local mapZoneOf = {}            -- [map id] = its zone index (GetMapInfoById's fourth answer)

---@param mapId integer
---@return integer mapType the map's type (MAPTYPE_*; 0 where the game does not answer)
---@return string name the map's name, "" where none
---@return integer|nil zoneIndex the zone index the game gives the map
local function MapInfo(mapId)
    local mapType = mapTypeOf[mapId]
    if mapType == nil then
        local ask = rawget(_G, "GetMapInfoById")
        local ok, name, kind, zoneIndex = false, nil, nil, nil
        if type(ask) == "function" then
            ok, name, kind, _, zoneIndex = pcall(ask, mapId)
        end
        if mapsKept >= 400 then
            mapNameOf, mapTypeOf, mapZoneOf, mapsKept = {}, {}, {}, 0
        end
        mapType = ok and type(kind) == "number" and kind or 0
        mapTypeOf[mapId], mapNameOf[mapId], mapsKept = mapType, ok and type(name) == "string" and string.gsub(name, "%^.*$", "") or "", mapsKept + 1
        mapZoneOf[mapId] = ok and type(zoneIndex) == "number" and zoneIndex or false
    end
    return mapType, mapNameOf[mapId], mapZoneOf[mapId] or nil
end

---@param text string|nil
---@return string Place.Key of it, kept
local function KeyOf(text)
    if type(text) ~= "string" then
        return ""
    end
    local key = keyOf[text]
    if not key then
        if keysKept >= MEMO_MOST then
            keyOf, keysKept = {}, 0
        end
        key = Place.Key(text)
        keyOf[text], keysKept = key, keysKept + 1
    end
    return key
end

---@return integer the game's MAPTYPE_ZONE (2 where the constant is not had)
local function ZoneMapType()
    local kind = rawget(_G, "MAPTYPE_ZONE")
    return type(kind) == "number" and kind or 2
end

---@param name string
---@return any the game's answer, nil where the function is not had or threw
local function AskGame(name)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, value = pcall(fn)
    return ok and value or nil
end

---@param name string
---@param arg any
---@return number|nil the game's answer where a positive number
local function AskNumber(name, arg)
    local fn = rawget(_G, name)
    if type(fn) ~= "function" then
        return nil
    end
    local ok, value = pcall(fn, arg)
    return ok and type(value) == "number" and value > 0 and value or nil
end

---Where the player stands, read from the game when the Scans are read, a scan begins or ends, or a trader opens; never
---a frame. The release gate's R2 (2026-12-08): the place is told by ids, never by a name that begins with another's.
---What the game's calls give (ESOUIDocumentation.txt; the ids as Smart Trader's LookupTables.lua holds them):
---  GetUnitZoneIndex("player") / GetZoneId: the zone he stands in; GetParentZoneId: the zone it lies under (itself at the
---  top). A city's districts are the overland zone (Wayrest: Stormhaven 19, its own parent); a refuge, a dungeon (the
---  Wayrest Sewers), a delve and a house are zones of their own under it (Mournhold's refuge 760 under Deshaan 57,
---  Wayrest's 752 under 19). GetCurrentMapId / GetMapInfoById: the world map's current map, its name, type and zone
---  index (Wayrest's city map 33, zone index 4 = Stormhaven's; the refuge's map 819, zone index 424 = the refuge's own
---  zone); DoesCurrentMapMatchMapForPlayerLocation: that map is where he stands. GetMapIdByZoneId: a zone's own map
---  (a refuge's is its map, 819; an overland zone's is the zone's map, the wild).
---The rules, in order: (1) the current map, where it is his and is a place's own map (a city's, or
---the map of the place under a zone he stands in): `the current map`; (2) under a zone, the map not his: that zone's
---own map, `the zone's own map`; (3) the map not his: the place's name read exactly (the subzone's, else the location's;
---under a zone the zone's), matched in ReadHere against the names of the traders' maps in his zone: `the place's exact
---name`; else `not told`. Standing in a refuge, its own traders are here, never the city's above it.
---@return table { zone, zoneId, zoneIndex, parentZoneId, under (a place under a zone), house, zoneMap, location, subzone,
---map, mapName, mapType, mapZoneIndex, his, city (the place's name, nil where not told), cityKey, mapId (the place's map,
---where told by a map), cityZoneIndex, how, why (where not told) }
function Place.PlayerCity()
    local zone, location, zoneId = Place.PlayerZone()
    local player = { zone = zone, zoneId = zoneId, location = location }
    player.zoneIndex = AskNumber("GetUnitZoneIndex", "player")
    player.parentZoneId = zoneId and TopZone(zoneId) or nil
    player.under = zoneId ~= nil and player.parentZoneId ~= zoneId
    player.house = AskNumber("GetCurrentZoneHouseId")
    player.zoneMap = zoneId and AskNumber("GetMapIdByZoneId", zoneId) or nil
    local mapId = AskGame("GetCurrentMapId")
    if type(mapId) == "number" and mapId > 0 then
        player.map = mapId
        player.mapType, player.mapName, player.mapZoneIndex = MapInfo(mapId)
    end
    player.his = AskGame("DoesCurrentMapMatchMapForPlayerLocation") == true
    local subzone = AskGame("GetPlayerActiveSubzoneName")
    subzone = type(subzone) == "string" and string.gsub(subzone, "%^.*$", "") or ""
    player.subzone = subzone
    -- (The map the game says is where he stands is his place by its id, whatever zone index it gives that map; only its
    -- being his zone's own map, outside a place under a zone, makes it the wild.)
    local named = player.map ~= nil and player.mapName ~= ""
    local zoneOwn = player.map ~= nil and (player.zoneMap and player.map == player.zoneMap or (not player.zoneMap and KeyOf(player.mapName) == KeyOf(zone)))
    if player.his and named and (player.under or not zoneOwn) then
        player.city, player.mapId, player.cityZoneIndex, player.how = player.mapName, player.map, player.mapZoneIndex, "the current map"
    elseif player.his and named then
        player.how, player.why = "not told", "not told: not in a city: the map he stands on is his zone's own (the wild)"
    elseif player.under and player.zoneMap then
        local _, name, zoneIndex = MapInfo(player.zoneMap)
        if name ~= "" then
            player.city, player.mapId, player.cityZoneIndex, player.how = name, player.zoneMap, zoneIndex or nil, "the zone's own map"
        end
    end
    if not player.city and not player.why then
        local name = player.under and zone or (subzone ~= "" and subzone or location)
        if name and name ~= "" and (player.under or KeyOf(name) ~= KeyOf(zone)) then
            player.city, player.cityZoneIndex, player.how = name, player.zoneIndex, "the place's exact name"
        else
            player.how, player.why = "not told", "not told: the map is not his and the game names no place but the zone"
        end
    end
    if player.city then
        player.cityKey = KeyOf(player.city)
    end
    return player
end

---@param one table a trader this week (Place.WeekTraders')
---@param player table Place.PlayerCity's
---@return boolean pinned the trader stands in the place he stands in, told by its map
---@return boolean named it has no map, and its city's name is exactly the place's: it cannot be told from that city's
---refuge (Smart Trader cuts " Outlaws Refuge" from a refuge's city; a saved stand holds city, zone and kiosk alone), so
---it is left out (the gate's R1)
local function InCityOf(mapId, city, zoneId, player)
    if not player.city then
        return false, false
    end
    if mapId then
        local _, name, zoneIndex = MapInfo(mapId)
        if player.mapId then
            -- The same map, or one of the same name in the same zone index (Elden Root's two); never a refuge's or a den's.
            return mapId == player.mapId or (name ~= "" and KeyOf(name) == player.cityKey and zoneIndex ~= nil and zoneIndex == player.cityZoneIndex), false
        end
        -- The place's exact name: the trader's map is named so, in the zone he stands in.
        return name ~= "" and KeyOf(name) == player.cityKey and zoneIndex ~= nil and zoneIndex == player.cityZoneIndex, false
    end
    local named = city ~= nil and KeyOf(city) == player.cityKey
        and not (zoneId and player.parentZoneId and TopZone(zoneId) ~= player.parentZoneId)
    return false, named
end

function Place.InCity(one, player)
    return InCityOf(one.mapId, one.city, one.zoneId, player)
end

---@return boolean the trader is of his place, pinned or left out by name (WeekTraders' `only`): no table made of it
local function OfPlace(mapId, city, zoneId, player)
    local pinned, named = InCityOf(mapId, city, zoneId, player)
    return pinned or named
end

---@param one table a trader this week
---@param player table
---@return boolean the trader stands in the zone he stands in (for the log's count)
function Place.InZoneOf(one, player)
    if one.zoneId and player.zoneId then
        return TopZone(one.zoneId) == TopZone(player.zoneId)
    end
    return one.zone ~= nil and player.zone ~= nil and KeyOf(one.zone) == KeyOf(player.zone)
end

---Every guild whose trader is on record this trader week (James, 2026-12-08 about 17:36: "It would be good to know, in
---the scans list, pretty much all the smart traders' information: where traders are and whether or not we scan
---them"): Smart Trader's answers in hand (the kiosk sweep and Place.Warm ask every guild it holds), then each guild's
---newest stand kept where it was noted this week. Read over the memos Place.Warm makes: no text is cut here.
---@param now integer
---@param only table|nil Place.PlayerCity's: list only the traders of his place (pinned, or left out by name: InCity), no
---table made of the others (part 6: a trader opened, a scan's end); the counts are of all
---@return table[] { guildId, name|nil (Smart Trader's), city, zone, zoneId|nil, mapId|nil } in no order
---@return table counts { stands (guilds with a stand kept), thisWeek, lastWeek (of those, by their newest), smart (Smart Trader's answers of this week) }
function Place.WeekTraders(now, only)
    local list, seen = {}, {}
    local start = Place.WeekStart(now)
    local counts = { stands = 0, thisWeek = 0, lastWeek = 0, smart = 0, smartLastWeek = 0, smartWeekStart = smartWeekStart }
    if Current() then
        for _ in pairs(staleSince) do
            counts.smartLastWeek = counts.smartLastWeek + 1
        end
        for guildId, stand in pairs(keptStand) do
            if keptWhere[guildId] ~= nil and now < (keptUntil[guildId] or 0) and (keptSince[guildId] or 0) >= start then
                local parts = PartsOf(stand)
                seen[guildId] = true
                if not only or OfPlace(keptMapId[guildId] or nil, parts.city, keptZoneId[guildId] or nil, only) then
                    list[#list + 1] = { guildId = guildId, name = keptName[guildId] or nil, city = parts.city, zone = parts.zone,
                        zoneId = keptZoneId[guildId] or nil, mapId = keptMapId[guildId] or nil }
                end
                counts.smart = counts.smart + 1
            end
        end
        if held then
            for guildId, stand in pairs(keptStand) do
                if keptWhere[guildId] == nil and not seen[guildId] and now < (keptUntil[guildId] or 0) and (keptSince[guildId] or 0) >= start then
                    local parts = PartsOf(stand)
                    seen[guildId] = true
                    if not only or OfPlace(keptMapId[guildId] or nil, parts.city, keptZoneId[guildId] or nil, only) then
                        list[#list + 1] = { guildId = guildId, name = keptName[guildId] or nil, city = parts.city, zone = parts.zone,
                            zoneId = keptZoneId[guildId] or nil, mapId = keptMapId[guildId] or nil }
                    end
                    counts.smart, counts.held = counts.smart + 1, (counts.held or 0) + 1
                end
            end
        end
    end
    local stands = GSL.Store.Stands()
    if stands then
        for guildId, text in pairs(stands.guilds) do
            if type(guildId) == "number" and type(text) == "string" then
                local since, place = NewestOf(text)
                local stand = place and stands.places[place]
                counts.stands = counts.stands + 1
                if since and since >= start and type(stand) == "string" then
                    counts.thisWeek = counts.thisWeek + 1
                    if not seen[guildId] then
                        local parts = PartsOf(stand)
                        if not only or OfPlace(nil, parts.city, nil, only) then
                            list[#list + 1] = { guildId = guildId, city = parts.city, zone = parts.zone }
                        end
                    end
                elseif since and since >= start - WEEK then
                    counts.lastWeek = counts.lastWeek + 1     -- (last week's: never here, never a row of its own: part 9)
                end
            end
        end
    end
    return list, counts
end

-- ---------------------------------------------------------------- the first reading in a load, ahead of need
-- The release gate's S1, and gsl-scans2's list of every trader this week: the first Scans opening of a UI load (or the
-- first trader opened) would ask Smart Trader of every guild and cut every stand's text in one frame (about 20 ms on
-- the console). That is done in steps on the add-on's queue instead: once in the add-on's own idle time after a load
-- (WARM_AFTER_ARRIVAL_MS) and, where the Scans or a trader come first, as they open, the rows a few frames later. Done
-- for a list of stands and one set of Smart Trader's answers (a callback of its lets them go: LetGo), it holds.
local WARM_AFTER_ARRIVAL_MS = 20000
local WARM_PER_STEP = 40            -- guilds a step (a step a frame: the queue's Tick)
local NO_STANDS = { guilds = {}, places = {} }
local warmFrom = nil                -- the list of stands the memos were made over
local warmGen = nil                 -- and the answers' generation (letGoes)
local warmJob = nil                 -- the job making them
local warmWaiting = {}              -- what waits for them: each called once when they are made

---@param job table
---@param deadlineMs integer
---@return boolean finished
local function WarmStep(job, deadlineMs)
    for _ = 1, WARM_PER_STEP do
        if job.phase == "smart" then
            local api = Api()
            local ok, guildId = false, nil
            if api and type(api.NextGuildId) == "function" then
                ok, guildId = pcall(api.NextGuildId, job.cursor)
            end
            if ok and type(guildId) == "number" then
                job.cursor = guildId
                Read(guildId, nil)
                local mapId = keptMapId[guildId]
                if mapId then
                    MapInfo(mapId)
                end
                local stand = keptStand[guildId]
                if stand then
                    KeyOf(PartsOf(stand).city)
                    WordsOfStand(stand)
                end
            else
                job.phase = "stands"
            end
        else
            job.at = job.at + 1
            local text = job.texts[job.at]
            if text == nil then
                return true
            end
            local _, place = NewestOf(text)
            local stand = place and job.stands.places[place]
            if type(stand) == "string" then
                KeyOf(PartsOf(stand).city)
                WordsOfStand(stand)
            end
        end
        if GetGameTimeMilliseconds() >= deadlineMs then
            break
        end
    end
    return false
end

---@param job table
---@param failed boolean
local function WarmDone(job, failed)
    warmJob = nil
    if not failed and job.gen == letGoes then
        warmFrom, warmGen = job.stands, job.gen
        LetHeldGo()         -- (every guild asked again: the answers held are let go)
    end
    local waiting = warmWaiting
    warmWaiting = {}
    for index = 1, #waiting do
        GSL.SafeCall("HereWarmed", waiting[index])
    end
end

---Are the memos the Scans' rows and the traders here are read by made for the stands kept and Smart Trader's answers
---now? Where not, they are made in steps.
---@param onReady function|nil called once they are made (not where they already are), or the job making them is dropped
---@return boolean ready they are made: the Scans can be read now, in this frame
---@return table|nil job the job making them, where they are not (a page waiting on it holds it as its reading)
function Place.Warm(onReady)
    Current()       -- (a callback of Smart Trader's lets its answers go here: LetGo, a new generation)
    local stands = GSL.Store.Stands() or NO_STANDS
    if warmFrom == stands and warmGen == letGoes then
        return true
    end
    if onReady then
        local known = false
        for index = 1, #warmWaiting do
            known = known or warmWaiting[index] == onReady
        end
        if not known then
            warmWaiting[#warmWaiting + 1] = onReady
        end
    end
    if not warmJob then
        -- Listed once (no text is cut here): each guild's stands; Smart Trader's guilds are walked by its API.
        local texts = {}
        for _, text in pairs(stands.guilds) do
            if type(text) == "string" then
                texts[#texts + 1] = text
            end
        end
        local api = Api()
        local smart = 0
        if api and type(api.GetGuildCount) == "function" then
            local ok, count = pcall(api.GetGuildCount)
            smart = ok and type(count) == "number" and count or 0
        end
        local job = { label = "here", quiet = true, stands = stands, texts = texts, at = 0, phase = "smart", gen = letGoes, Step = WarmStep, Done = WarmDone }
        if smart + #texts <= WARM_PER_STEP then
            -- No more than a step's work (a few guilds on record): made now, and read in this frame.
            while not WarmStep(job, math.huge) do end
            warmFrom, warmGen = stands, letGoes
            LetHeldGo()
            return true
        end
        warmJob = GSL.Query.Enqueue(job)
    end
    return false, warmJob
end

---@return boolean Smart Trader answers (installed, with its API)
function Place.Answers()
    return Api() ~= nil
end

---@param guildId integer
---@return string|nil the guild's name as Smart Trader holds it (a guild of no scan)
function Place.GuildName(guildId)
    local api = Api()
    local record = api and Ask(api.GetGuildById, guildId)
    local name = record and record.guildName
    return type(name) == "string" and name ~= "" and name or nil
end

-- ---------------------------------------------------------------- the weeks before this one (gsl-scans2, 2026-12-08)
-- James, 2026-12-08 about 19:05: "As I'm browsing around, I'm looking at the scans. I think it would be nice to see, on
-- a guild, where the previous locations were, at least for a while. I don't know how many weeks back is relevant, maybe
-- 4 weeks back or something. I don't really know. If it's cheap, you could hold more of them too. I think that would be
-- nice to see, probably on the tooltip, not in the table, obviously."
-- So each guild's place in each of the last PastUtils.WEEKS trader weeks is kept (world.pastStands, PastUtils packs it:
-- a place by its number in the record's own list of places, nothing for a week of which nothing is known), and a Scans
-- row's tooltip reads one guild's entry (Place.Before). Written two ways, never from where he stands:
--   1. at a load (the load's sweep begins with the record's work, Place.PastBegin/PastStep, in its own steps; and the
--      first sweep after a turnover while he plays): the record moved on to this week (a week passed, an
--      unknown week; older than WEEKS, dropped), then every stand kept filled in where its week is held and empty (a
--      stand is noted from Smart Trader's answer of its week: that place is known for that week). The first load of this
--      build begins it so, from the stands alone (this week's, last week's, older ones kept).
--   2. by every sweep: this week's place of each guild Smart Trader answers (Place.NoteStand's stand).
-- A week with no stand on record is unknown and left out of the line: the add-on cannot know that a guild held no
-- trader (Smart Trader not knowing a kiosk is not that knowledge; fix-gate-2 S1, 2026-12-08: through 083e0d91 a
-- `no trader` was written where Smart Trader knew half its guilds, and guilds that held a trader read it).
-- An earlier week's place pins nothing, counts nothing and is never Next: Place.WeekTraders reads no part of it.
local PastUtils = GSL.PastUtils
Place.PAST_PER_STEP = 12        -- guilds a step of the load's work on the record (below): 13 stands each, about 0.6 ms on the Mac

---@return table|nil the record, where it is in shape enough to read and write (the load's work refuses one out of shape)
local function PastRecord()
    local record = GSL.Store.Past()
    if type(record) == "table" and type(record.guilds) == "table" and type(record.places) == "table" and type(record.week) == "number" then
        return record
    end
    return nil
end

local pastNumberOf, pastNumberFrom = {}, nil     -- [place text] = its number in the record's list pastNumberFrom

---A place's number in a record's own list (a list of text numbered 1..n with no hole: PastUtils.ShapeHead, or built
---here), added at its end where `add` and it is not there.
---@param places string[]
---@param place string
---@param add boolean
---@return integer|nil
local function PastNumber(places, place, add)
    if places ~= pastNumberFrom then
        for text in pairs(pastNumberOf) do
            pastNumberOf[text] = nil
        end
        for index = 1, #places do
            if pastNumberOf[places[index]] == nil then
                pastNumberOf[places[index]] = index
            end
        end
        pastNumberFrom = places
    end
    local number = pastNumberOf[place]
    if not number and add then
        number = #places + 1
        places[number] = place
        pastNumberOf[place] = number
    end
    return number
end

---@param stand string a stand of the stands' list ("city/zone/kiosk")
---@return string the place as the record keeps it ("city/zone": the kiosk's name is never shown)
local function PastPlaceOfStand(stand)
    local parts = PartsOf(stand)
    return PastUtils.PlaceOf(parts.city, parts.zone)
end

-- The load's work on the record, in steps of the add-on's queue (the load's sweep's first work, SweepStep): the record
-- read and checked entry by entry; where a week has turned over, a new record built beside it (each entry moved on,
-- its places renumbered into a new list that holds only the places a kept week points at, the stands' newest filled in
-- where their week is empty) and put in place whole at the end; where there is none or it is out of shape, one begun
-- from every stand kept. Until then the record kept is the one read: a tooltip reads it as it stood, never half.

---@param job table
local function PastNewRecord(job)
    job.new = { v = PastUtils.VERSION, week = job.current, places = {}, guilds = {} }
end

---@param now integer
---@param load boolean a load's (its line says "at this load")
---@return table the work begun
function Place.PastBegin(now, load)
    local start = Place.WeekStart(now)
    local current = PastUtils.Idx(start)
    local raw = GSL.Store.Past()
    local job = { start = start, current = current, from = raw, load = load, keys = {}, at = 0, filled = 0, guilds = 0, deep = 0, moved = 0 }
    if raw ~= nil then
        local ok, why, places = PastUtils.ShapeHead(raw)
        if ok and raw.week - current >= 2 then
            -- (Fix-gate-2 N1: a record more than a week's length ahead of the game's trader week is a clock read wrong
            -- once: refused whole. One a week ahead, a clock a few minutes off at the turnover, is read as it is: no week
            -- shifted, its position 2 this week's, and it is moved on once the clock reaches it.)
            ok, why = false, string.format("its newest week %d week(s) ahead of this one", raw.week - current)
        end
        if ok then
            job.old, job.places = raw, places
        else
            job.refused = why
        end
    end
    if job.old then
        job.phase, job.moved = "entries", current - raw.week
        if job.moved > 0 then
            PastNewRecord(job)
            -- (The old numbers to the new: a closure made once a job.)
            local new, oldPlaces = job.new, raw.places
            job.renumber = function(old)
                return PastNumber(new.places, oldPlaces[old], true)
            end
        end
        for guildId in pairs(raw.guilds) do
            job.keys[#job.keys + 1] = guildId
        end
    else
        job.phase = "stands"
        PastNewRecord(job)
    end
    return job
end

---A step's guilds of the stands kept, filled into the new record where their week is held and nothing is known of it
---yet: every stand where the record is begun; each guild's newest where a week rolled in (the week just ended).
---@param job table
---@param guildId integer
local function PastFromStand(job, guildId)
    local stands = job.stands
    local text = stands.guilds[guildId]
    if type(guildId) ~= "number" or type(text) ~= "string" then
        return
    end
    local new = job.new
    local entry = new.guilds[guildId]
    local before = entry
    local since, number = 0, 0
    local from = 1
    if job.old then
        -- (Its newest stand alone: from the byte after the one before last ";".)
        from = #text
        while from > 1 and string.byte(text, from - 1) ~= 59 do
            from = from - 1
        end
        if from == #text then
            from = 1
        end
    end
    for at = from, #text do
        local byte = string.byte(text, at)
        if byte == 44 then          -- ","
            since, number = number, 0
        elseif byte == 59 then      -- ";"
            local pos = job.current - PastUtils.WeekOf(since, job.start, job.current) + 1
            local stand = stands.places[number]
            if pos >= 1 and pos <= PastUtils.WEEKS + 1 and type(stand) == "string" and PastUtils.Get(entry, pos) == nil then
                entry = PastUtils.Set(entry, pos, PastNumber(new.places, PastPlaceOfStand(stand), true))
            end
            number = 0
        else
            number = number * 10 + byte - 48
        end
    end
    if entry ~= before and entry ~= "" then
        new.guilds[guildId], job.filled = entry, job.filled + 1
    end
end

---@param job table
local function PastSay(job)
    local record = job.new or job.old
    local how
    if job.abandoned then
        how = "the record or the stands were forgotten while it was read: nothing written"
    elseif job.refused then
        how = string.format("the record kept was out of shape (%s): refused whole, begun anew from the stands kept (%d guild(s))", job.refused, job.filled)
    elseif not job.old then
        how = string.format("begun at this load from the stands kept (%d guild(s))", job.filled)
    elseif job.moved == 1 then
        how = "moved in" .. (job.load and " at this load" or " (a turnover while he played)") .. ": the week of " .. ScanUtils.UtcText(job.start - WEEK)
    elseif job.moved > 1 then
        how = string.format("moved in%s: the week of %s, and %d week(s) before it with no load in them (unknown)", job.load and " at this load" or " (a turnover while he played)",
            ScanUtils.UtcText(job.start - WEEK), job.moved - 1)
    else
        how = "no week moved in at this load"
    end
    GSL.Log("stands before: %d guild(s) with earlier weeks on record, %d week(s) deep (%d kept); the record takes about %.1f KB of saved variables (%d place(s) of its own); %s",
        job.guilds, job.deep, PastUtils.WEEKS, PastUtils.Bytes(record) / 1024, #record.places, how)
end

---One step of the load's work on the record: Place.PAST_PER_STEP guilds at most.
---@param job table
---@return boolean finished
function Place.PastStep(job)
    local most = Place.PAST_PER_STEP
    while most > 0 do
        if job.phase == "entries" then
            job.at = job.at + 1
            local guildId = job.keys[job.at]
            if guildId == nil then
                if job.new then
                    job.phase, job.keys, job.at, job.stands = "stands", {}, 0, GSL.Store.Stands()
                    for id in pairs(job.stands and job.stands.guilds or {}) do
                        job.keys[#job.keys + 1] = id
                    end
                else
                    job.phase = "done"
                end
            else
                local text = job.old.guilds[guildId]
                local ok, why = PastUtils.EntryOk(guildId, text, job.places)
                if not ok then
                    -- Refused whole: begun anew from every stand kept.
                    job.refused, job.old, job.renumber = why, nil, nil
                    PastNewRecord(job)
                    job.phase, job.keys, job.at, job.guilds, job.deep = "stands", {}, 0, 0, 0
                    job.stands = GSL.Store.Stands()
                    for id in pairs(job.stands and job.stands.guilds or {}) do
                        job.keys[#job.keys + 1] = id
                    end
                elseif job.new then
                    job.new.guilds[guildId] = PastUtils.Carry(text, job.moved, job.renumber)
                else
                    local deepest = PastUtils.Depth(text)
                    if deepest > 0 then
                        job.guilds = job.guilds + 1
                        if deepest > job.deep then
                            job.deep = deepest
                        end
                    end
                end
                most = most - 1
            end
        elseif job.phase == "stands" then
            if job.stands == nil and job.at == 0 then
                job.stands = GSL.Store.Stands()
                for id in pairs(job.stands and job.stands.guilds or {}) do
                    job.keys[#job.keys + 1] = id
                end
            end
            job.at = job.at + 1
            local guildId = job.keys[job.at]
            if guildId == nil then
                job.phase, job.keys, job.at = "count", {}, 0
                for id in pairs(job.new.guilds) do
                    job.keys[#job.keys + 1] = id
                end
            else
                PastFromStand(job, guildId)
                most = most - 1
            end
        elseif job.phase == "count" then
            job.at = job.at + 1
            local guildId = job.keys[job.at]
            if guildId == nil then
                job.phase = "done"
            else
                local deepest = PastUtils.Depth(job.new.guilds[guildId])
                if deepest > 0 then
                    job.guilds = job.guilds + 1
                    if deepest > job.deep then
                        job.deep = deepest
                    end
                end
                most = most - 1
            end
        else
            -- Put in place whole, where nothing forgot the record or the stands read since it began.
            if GSL.Store.Past() ~= job.from or (job.stands and GSL.Store.Stands() ~= job.stands) then
                job.abandoned = true
            elseif job.new then
                GSL.Store.SetPast(job.new)
            end
            PastSay(job)
            return true
        end
    end
    return false
end

---The load's work on the record whole, in one call (its steps run one after another).
---@param now integer
function Place.PastLoad(now)
    local job = Place.PastBegin(now, true)
    while not Place.PastStep(job) do
    end
end

---A sweep's stand as the record keeps it, a refuge by its own name (fix-gate-2 N2): Smart Trader cuts " Outlaws Refuge"
---from a refuge trader's city (its WithoutRefuge), so where the answer's map (Read: keptMapId) is named "<city> Outlaws
---Refuge" the place is that refuge, never the city above it. (The stands kept hold no map: weeks begun from them at
---the first load of this build word a refuge as its city.)
---@param guildId integer
---@param stand string
---@return string
local function PastPlaceOfNote(guildId, stand)
    local parts = PartsOf(stand)
    local city = parts.city
    local mapId = keptWhere[guildId] ~= nil and keptMapId[guildId]
    if city and mapId then
        local _, name = MapInfo(mapId)
        if #name > #city and string.sub(name, 1, #city) == city and string.upper(string.sub(name, #city + 1)) == " OUTLAWS REFUGE" then
            city = name
        end
    end
    return PastUtils.PlaceOf(city, parts.zone)
end

---@param now integer
---@return boolean the record is of a week before this one (a turnover with no load since: the next sweep's first work)
PastBehind = function(now)
    local record = PastRecord()
    return record ~= nil and record.week < PastUtils.Idx(Place.WeekStart(now))
end

---A sweep's place of a guild this week (Place.NoteStand's stand), into the record's this week. Where the record is of
---a week before this one, nothing: the next sweep moves the week in first (NewSweep).
---@param guildId integer
---@param stand string
---@param now integer
PastNote = function(guildId, stand, now)
    local record = PastRecord()
    if not record then
        return
    end
    local pos = record.week - PastUtils.Idx(Place.WeekStart(now)) + 1
    if pos < 1 or pos > PastUtils.WEEKS + 1 then
        if pos < 1 then
            sweepFull, sweepAgain = true, true      -- (the turnover came mid-sweep: a sweep of every guild follows, the week moved in first)
        end
        return
    end
    local place = PastPlaceOfNote(guildId, stand)
    local number = PastNumber(record.places, place, false)
    if number and PastUtils.Get(record.guilds[guildId], pos) == number then
        return
    end
    number = number or PastNumber(record.places, place, true)
    record.guilds[guildId] = PastUtils.Set(record.guilds[guildId], pos, number)
end

local wordPlaces = nil          -- (the list Before reads its words from, for PastWord: no closure made a tooltip)

---@param place integer
---@return string|nil its words as the row's Where words a place: the city, else the zone (never a kiosk's name)
local function PastWord(place)
    return PastUtils.PlaceWord(wordPlaces and wordPlaces[place])
end

---The Scans row's tooltip block of a guild's earlier weeks: one guild's entry read (PastUtils.BeforeLine), when the
---tooltip is laid out for the row under the cursor. Never throws on an entry out of shape (its odd bytes read as nothing).
---@param guildId integer
---@param now integer
---@return string|nil "Before: Mournhold 1w, Wayrest 2w-3w, Elden Root 5w"; nil where no earlier week is known
function Place.Before(guildId, now)
    local record = PastRecord()
    local text = record and record.guilds[guildId]
    if type(text) ~= "string" or type(now) ~= "number" then
        return nil
    end
    local shift = PastUtils.Idx(Place.WeekStart(now)) - record.week
    wordPlaces = record.places
    local line = PastUtils.BeforeLine(text, shift, PastWord)     -- (a record a week ahead: shift -1, no week shifted)
    wordPlaces = nil
    return line
end

if rawget(_G, "EVENT_PLAYER_ACTIVATED") and rawget(_G, "EVENT_MANAGER") then
    EVENT_MANAGER:RegisterForEvent(GSL.name .. "_Kiosks", EVENT_PLAYER_ACTIVATED, GSL.Guard("KioskArrival", function()
        EVENT_MANAGER:UnregisterForEvent(GSL.name .. "_Kiosks", EVENT_PLAYER_ACTIVATED)
        sweepLoad, sweepFull = true, true
        SweepLater(SWEEP_AFTER_ARRIVAL_MS)
        -- (The traders here's memos, made in the add-on's own steps well after the arrival's peak: Place.Warm.)
        zo_callLater(GSL.Guard("HereWarm", function() Place.Warm() end), WARM_AFTER_ARRIVAL_MS)
    end))
end

GSL.Place = Place

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("PlaceActions")
end
