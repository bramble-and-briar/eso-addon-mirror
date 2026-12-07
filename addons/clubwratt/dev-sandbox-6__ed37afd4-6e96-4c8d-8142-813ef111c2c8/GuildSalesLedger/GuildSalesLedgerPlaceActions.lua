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

---Smart Trader said something changed. Runs inside Smart Trader's own handlers: a flag, nothing more.
local function OnChange()
    changed = true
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
---@return string|nil stand its city and zone as the stands save them, "Mournhold/Deshaan"; nil beside a nil where
local function Read(guildId, guildName)
    local api = Api()
    if not api then
        return nil
    end
    if api ~= registeredWith then
        registeredWith = api
        if type(api.RegisterCallback) == "function" then
            pcall(api.RegisterCallback, Place.CALLBACK_KEY, OnChange)
        end
    end
    if changed or api ~= keptFrom then
        LetGo()
        keptFrom = api
    end
    local now = GetTimeStamp()
    local where = keptWhere[guildId]
    if where then
        if now < keptUntil[guildId] then
            return where, keptStand[guildId]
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
    where = record and record.traderKnown == true and ScanUtils.Where(record.city, record.zone) or nil
    local stand = where and (type(record.city) == "string" and record.city or "") .. "/" .. (type(record.zone) == "string" and record.zone or "") or nil
    local validUntil = record and record.validUntil
    if where and type(validUntil) == "number" then
        if now < validUntil then
            keptWhere[guildId], keptUntil[guildId], keptStand[guildId] = where, validUntil, stand
            return where, stand
        end
    elseif where then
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
local whereOf = {}          -- [place number] = its ScanUtils.Where text, or false: made once a place is read
local whereFrom = nil       -- the list of places whereOf was made from (a Forget or a load makes another)

---Note where a guild's trader stands now, as Smart Trader answers it, where that differs from
---the guild's newest stand. Called when a scan of the trader is kept (ScanActions' Finish).
---@param guildId integer
---@param guildName string|nil
---@param time integer the scan's time, seconds since 1970
---@return boolean noted
function Place.NoteStand(guildId, guildName, time)
    if type(guildId) ~= "number" or type(time) ~= "number" then
        return false
    end
    local _, stand = Read(guildId, guildName)
    if not stand then
        return false
    end
    local stands = GSL.Store.Stands(true)
    local places, place = stands.places, nil
    for index = 1, #places do
        if places[index] == stand then
            place = index
            break
        end
    end
    local text = stands.guilds[guildId] or ""
    if place and tonumber(string.match(text, "(%d+);$")) == place then
        return false
    end
    if not place then
        place = #places + 1
        places[place] = stand
    end
    text = text .. string.format("%d,%d;", math.floor(time), place)
    local _, count = string.gsub(text, ";", ";")
    for _ = MAX_STANDS + 1, count do
        text = string.sub(text, string.find(text, ";", 1, true) + 1)
    end
    stands.guilds[guildId] = text
    return true
end

---@param places string[]
---@param place integer
---@return string|nil
local function WhereOf(places, place)
    if places ~= whereFrom then
        for index in pairs(whereOf) do
            whereOf[index] = nil
        end
        whereFrom = places
    end
    local where = whereOf[place]
    if where == nil then
        local city, zone = string.match(tostring(places[place] or ""), "^(.-)/(.*)$")
        where = city and ScanUtils.Where(city, zone) or false
        whereOf[place] = where
    end
    return where or nil
end

---Where a guild's trader stood at a time: the newest stand noted at or before it. Reads the saved
---text byte by byte: no table and no text is made a call.
---@param guildId integer
---@param time integer seconds since 1970
---@return string|nil where "Mournhold, Deshaan" (as Place.Of words it); nil where none was noted by then
---@return integer|nil since when that stand was noted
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
    local where = WhereOf(stands.places, best)
    if not where then
        return nil
    end
    return where, bestSince
end

GSL.Place = Place
