-- SmartTraderAPI.lua: what Smart Trader has gathered, for other add-ons to read (SmartTrader.API, version 1)
--
-- the user, 2026-12-06: "We need to depend on the Smart Trader add-on, and the Smart Trader add-on
-- that we created needs to expose the information about the guilds that it has gathered so that
-- other add-ons can use it."
--
-- Read-only for a consumer: every function here reads, except RegisterCallback and
-- UnregisterCallback, which keep or drop the consumer's own function. A consumer is handed plain
-- values and a record it owns (a copy), never one of Smart Trader's tables. Every function answers
-- with any argument, before the saved variables are loaded and over odd saved data (a field of the
-- wrong type counts as absent), and none throws into its caller: on a console a Lua error is
-- swallowed and silently ends the caller's work. README.md, "API for other add-ons", is the contract.

local SmartTrader = SmartTrader

local API = { VERSION = 1 }

local SIZE_NAMES = { "small", "medium", "large", "gigantic" }

---@return table|nil savedVars The saved variables once the load event has brought them (the game's interface table over the data: read through it by field, never with rawget or pairs)
local function SavedVars()
    local state = SmartTrader.state
    local savedVars = type(state) == "table" and state.savedVars or nil
    if type(savedVars) == "table" then
        return savedVars
    end
    return nil
end

---@return table|nil guildDataById
local function Guilds()
    local savedVars = SavedVars()
    local guilds = savedVars and savedVars.guildDataById or nil
    if type(guilds) == "table" then
        return guilds
    end
    return nil
end

---@param value any
---@return string|nil text The value when it is a string with something in it
local function Text(value)
    if type(value) == "string" and value ~= "" then
        return value
    end
    return nil
end

---@param value any
---@return string|nil text The text without the game's grammar marks ("Livia Tappo^F") and outer spaces
local function Clean(value)
    local text = Text(value)
    if not text then
        return nil
    end
    if string.find(text, "^", 1, true) then
        text = string.gsub(text, "%^%w+", "")
    end
    if string.find(text, "^%s") or string.find(text, "%s$") then
        text = string.gsub(text, "^%s+", "")
        text = string.gsub(text, "%s+$", "")
    end
    return Text(text)
end

-- A function of the API: `body` run inside pcall, `fallback` answered when it throws. The first
-- error of each function goes to the log (LibConsoleLogger, when installed) and the rest stay quiet.
local reported = {}
local function Report(name, err)
    if reported[name] then
        return
    end
    reported[name] = true
    pcall(function()
        SmartTrader.GetLogger():Log("[SmartTrader] API " .. tostring(name) .. " failed: " .. string.sub(tostring(err), 1, 300))
    end)
end

local function Guarded(name, body, fallback)
    return function(first, second)
        local ok, result = pcall(body, first, second)
        if ok then
            return result
        end
        Report(name, result)
        return fallback
    end
end

-- ---------------------------------------------------------------------------
-- The record
-- ---------------------------------------------------------------------------

-- ---------------------------------------------------------------------------
-- Where a trader stands
-- ---------------------------------------------------------------------------
-- the user, 2026-12-06: "when we're recording the location, sometimes it's recording the place that
-- I accessed my bank from, which is not actually the city that the trader is in. We want to use the
-- Smart Trader add-on to determine the actual locations, and that stuff will need to be exposed as
-- well."
--
-- Two sources say where a trader stands: what was gathered (the Guild Finder's kiosk text, or the
-- zone the game names at the kiosk) and the lookup tables' map pins by trader name. The tables
-- list one trader under several maps (a pin drawn on a map it lies outside of, a second map of the
-- same city), so a pin counts only when it lies ON its map (x and y within 0 to 1) and AGREES
-- with what was gathered; where none agrees the map fields stay nil. Never a guess.
--
-- A trader's `city` is the same whichever way it was learnt, and is never "... Outlaws Refuge":
-- the Guild Finder says "Zulgozu in Daggerfall" of a trader in Daggerfall's refuge and "Amwuana
-- in Skingrad Outlaws Refuge" of one in Skingrad's, and at the kiosk the tables' map is the
-- refuge's. The refuge stays readable in `mapName`.

local SEPARATORS = { " in ", " on ", " near ", " at " } -- GuildUtils.ParseKioskAttribute's, in its order

---@type table|nil Names from the lookup tables, built at the first place asked for
local index = nil

---@param text string
---@return string key What two names are compared by: upper case, a leading "the " dropped
local function Key(text)
    local key = string.upper(text)
    if string.sub(key, 1, 4) == "THE " then
        key = string.sub(key, 5)
    end
    return key
end

---@return table index
local function Index()
    if index then
        return index
    end
    local built = {
        zoneNameById = {},   -- zoneId -> the zone's name ("Glenumbra")
        zoneKeyById = {},    -- zoneId -> Key of that name
        zoneIdByKey = {},    -- Key of a zone's name -> zoneId
        keyByMapId = {},     -- mapId -> Key of the map's name
        namedParentByKey = {}, -- Key of a map's name -> its parent zone id; false where maps of that name lie in different zones
    }
    local tables = SmartTrader.LookupTables
    local maps = type(tables) == "table" and tables.MapById or nil
    if type(maps) == "table" then
        -- A zone's name is the name of its own map: a zone-type map (mapType 2) whose zone is its
        -- parent zone. Where a zone has none (Fargrave), a zone-type map inside it names it.
        -- test/run.lua ("the lookup tables name each zone once") holds the tables to there being
        -- one such name a zone, so this does not hang on the order a table is walked in.
        for pass = 1, 2 do
            for _, map in pairs(maps) do
                local zoneId = type(map) == "table" and map.mapType == 2 and map.parentZoneId or nil
                if type(zoneId) == "number" and zoneId ~= 0 and Text(map.mapName) and not built.zoneNameById[zoneId]
                    and (pass == 2 or map.zoneId == zoneId) then
                    built.zoneNameById[zoneId] = map.mapName
                end
            end
        end
        for zoneId, name in pairs(built.zoneNameById) do
            local key = Key(name)
            built.zoneKeyById[zoneId] = key
            -- Two zones share the name Stirk: by a name alone the lower id is meant, whatever the order walked.
            if not built.zoneIdByKey[key] or zoneId < built.zoneIdByKey[key] then
                built.zoneIdByKey[key] = zoneId
            end
        end
        for mapId, map in pairs(maps) do
            if type(mapId) == "number" and type(map) == "table" and Text(map.mapName) then
                local key = Key(map.mapName)
                built.keyByMapId[mapId] = key
                local parent = map.parentZoneId
                if type(parent) == "number" and parent ~= 0 then
                    if built.namedParentByKey[key] == nil then
                        built.namedParentByKey[key] = parent
                    elseif built.namedParentByKey[key] ~= parent then
                        built.namedParentByKey[key] = false
                    end
                end
            end
        end
    end
    index = built
    return built
end

local REFUGE = " OUTLAWS REFUGE"

---@param name string
---@return string city The name without a closing " Outlaws Refuge" ("Skingrad Outlaws Refuge" is in Skingrad)
local function WithoutRefuge(name)
    if string.upper(string.sub(name, -#REFUGE)) == REFUGE then
        return string.sub(name, 1, #name - #REFUGE)
    end
    return name
end

---@param text string
---@param token string
---@return integer|nil position Of the last plain occurrence
local function LastPlain(text, token)
    local last, from = nil, 1
    while true do
        local found = string.find(text, token, from, true)
        if not found then
            return last
        end
        last = found
        from = found + 1
    end
end

---The place in the Guild Finder's kiosk text, the part after the trader's name: before its last
---comma the city, village or landmark, after it the zone ("Aniama in Koeglin Village,
---Stormhaven"); with no comma the one place named ("Zulgozu in Daggerfall").
---@param kioskText string
---@return string|nil place
---@return string|nil zone
local function PlaceInKioskText(kioskText)
    local rest = nil
    for i = 1, #SEPARATORS do
        local position = LastPlain(kioskText, SEPARATORS[i])
        if position then
            rest = Clean(string.sub(kioskText, position + #SEPARATORS[i]))
            break
        end
    end
    if not rest then
        return nil, nil
    end
    local comma = LastPlain(rest, ",")
    if comma then
        return Clean(string.sub(rest, 1, comma - 1)), Clean(string.sub(rest, comma + 1))
    end
    return rest, nil
end

---The lookup tables' pin for a trader that lies on its map and agrees with what was gathered.
---The better agreement wins; then, of maps sharing a name, the one that is its zone's own
---(zoneId == parentZoneId) before a second map of the place, then the lower map id.
---@param traderName string Cleaned
---@param placeKey string|nil Key of the place in the kiosk text
---@param zoneKey string|nil Key of the zone in the kiosk text, or of the zone learnt at the kiosk
---@param atKiosk boolean The zone was learnt at the kiosk
---@return table|nil pin
---@return table|nil map
---@return integer|nil agreement 1 the map is named as the place, 2 the pin's zone is the zone said, 3 the one place said is the pin's zone, 4 the place's own map lies in the pin's zone, 5 the map's name begins with the place's
---Under 2 and 4 the pin counts only on the zone's own map (a trader in the wild, or a city's
---trader drawn on the zone's map): any other map of that zone is another place than the one
---said, unless it is named with it ("Windhelm Outlaws Refuge" for Windhelm), which is 5.
local function AgreeingPin(traderName, placeKey, zoneKey, atKiosk)
    local tables = SmartTrader.LookupTables
    if type(tables) ~= "table" then
        return nil, nil, nil
    end
    local keysByTrader, traderByKey, pinByKey, maps = tables.KioskTraderKeysByTraderKey, tables.KioskTraderByKey, tables.KioskPinByKey, tables.MapById
    if type(keysByTrader) ~= "table" or type(traderByKey) ~= "table" or type(pinByKey) ~= "table" or type(maps) ~= "table" then
        return nil, nil, nil
    end
    local traderKeys = keysByTrader[string.upper(traderName)]
    if type(traderKeys) ~= "table" then
        return nil, nil, nil
    end
    local names = Index()
    local placePrefix = placeKey and (placeKey .. " ") or nil
    -- "Vivec City Refuge" is the Guild Finder's word for the map "Vivec City Outlaws Refuge".
    local refugeKey = nil
    if placeKey and string.sub(placeKey, -7) == " REFUGE" and string.sub(placeKey, -#REFUGE) ~= REFUGE then
        refugeKey = string.sub(placeKey, 1, -8) .. REFUGE
    end
    local bestPin, bestMap, bestAgreement, bestScore = nil, nil, nil, nil
    for i = 1, #traderKeys do
        local row = traderByKey[traderKeys[i]]
        local pin = type(row) == "table" and pinByKey[row.pinKey] or nil
        local map = type(pin) == "table" and maps[pin.mapId] or nil
        if type(map) == "table" and type(pin.x) == "number" and type(pin.y) == "number"
            and pin.x >= 0 and pin.x <= 1 and pin.y >= 0 and pin.y <= 1 then
            local mapKey = names.keyByMapId[pin.mapId]
            local pinZoneKey = names.zoneKeyById[pin.parentZoneId]
            local agreement = nil
            local zoneOwn = mapKey ~= nil and mapKey == pinZoneKey
            local onPlace = placePrefix ~= nil and mapKey ~= nil and string.sub(mapKey, 1, #placePrefix) == placePrefix
            if atKiosk then
                if zoneKey and pinZoneKey == zoneKey then
                    agreement = 2
                end
            elseif placeKey and mapKey ~= nil and (mapKey == placeKey or mapKey == refugeKey) then
                agreement = 1
            elseif zoneKey and pinZoneKey == zoneKey and zoneOwn then
                agreement = 2
            elseif placeKey and not zoneKey and pinZoneKey == placeKey then
                agreement = 3
            elseif placeKey and names.namedParentByKey[placeKey] and names.namedParentByKey[placeKey] == pin.parentZoneId and zoneOwn then
                agreement = 4
            elseif onPlace then
                agreement = 5
            end
            if agreement then
                local score = agreement * 10 + (map.zoneId ~= map.parentZoneId and 1 or 0)
                if not bestScore or score < bestScore or (score == bestScore and pin.mapId < bestPin.mapId) then
                    bestPin, bestMap, bestAgreement, bestScore = pin, map, agreement, score
                end
            end
        end
    end
    return bestPin, bestMap, bestAgreement
end

---The Guild Finder's kiosk text of an entry, where it is that trader's: it begins with his name.
---An entry the kiosk spoke for last, or one whose text is of another trader (odd data: the
---gathering as read never leaves one), is read as learnt at the kiosk and its text is not given.
---@param entry table
---@param traderName string|nil Cleaned
---@return string|nil kioskText As held
local function KioskTextOf(entry, traderName)
    local text = entry.locationSource ~= "kiosk" and Text(entry.kioskName) or nil
    local cleaned = text and traderName and Clean(text) or nil
    if not cleaned then
        return nil
    end
    if string.sub(cleaned, 1, #traderName) ~= traderName then
        -- Smart Trader's parse joins runs of spaces in the name it keeps; the text is kept as it came.
        if not string.find(cleaned, "%s%s") then
            return nil
        end
        cleaned = string.gsub(cleaned, "%s+", " ")
        if string.sub(cleaned, 1, #traderName) ~= traderName then
            return nil
        end
    end
    local after = string.sub(cleaned, #traderName + 1, #traderName + 1)
    if after ~= "" and after ~= " " and after ~= "," then
        return nil -- "Zarumba in ..." is not Zarum's
    end
    return text
end

---Write the place fields of `record` for an entry whose trader is of this week.
---@param record table
---@param entry table
---@param traderName string|nil Cleaned
---@param kioskText string|nil The Guild Finder's text where it is that trader's (KioskTextOf)
local function FillPlace(record, entry, traderName, kioskText)
    local names = Index()
    -- What was gathered: the place and zone in the Guild Finder's text; or, learnt at the kiosk
    -- (no kiosk text of this trader, or a text that names no place), the zone the game gave, kept as `city`.
    local place, zone, atKiosk = nil, nil, false
    if kioskText then
        place, zone = PlaceInKioskText(kioskText)
    end
    if not place and not zone then
        zone = Clean(entry.city)
        atKiosk = true
    end
    local placeKey, zoneKey = place and Key(place) or nil, zone and Key(zone) or nil

    local pin, map, agreement = nil, nil, nil
    if traderName then
        pin, map, agreement = AgreeingPin(traderName, placeKey, zoneKey, atKiosk)
    end

    local city, zoneId = nil, nil
    if pin then
        record.mapId, record.mapName, record.mapX, record.mapY = pin.mapId, map.mapName, pin.x, pin.y
        local mapKey = names.keyByMapId[pin.mapId]
        local pinZoneKey = names.zoneKeyById[pin.parentZoneId]
        if place and (agreement == 2 or agreement == 4 or agreement == 5) then
            -- The Guild Finder's own word: a landmark the tables have no map of ("Greenheart"), or a
            -- city whose trader's pin is on its refuge's or its zone's map ("Windhelm").
            city = place
        elseif mapKey ~= nil and mapKey == pinZoneKey then
            city = nil -- the zone's own map: a trader in the wild, or the one place said is the zone
        elseif mapKey ~= nil and pinZoneKey ~= nil and string.sub(mapKey, 1, #pinZoneKey + 1) == pinZoneKey .. " " then
            -- The map's name only extends its zone's ("Fargrave City District" in Fargrave): the city
            -- is the zone's name, which is the place the Guild Finder says ("Livia Tappo in Fargrave")
            -- and what the kiosk has to go by.
            city = names.zoneNameById[pin.parentZoneId]
        else
            city = Text(map.mapName) -- the place as its map names it ("The Hollow City", "Brass Fortress")
        end
        if names.zoneNameById[pin.parentZoneId] then
            zoneId = pin.parentZoneId
        end
    elseif zone or atKiosk then
        city = place
        zoneId = zoneKey and names.zoneIdByKey[zoneKey] or nil
    elseif placeKey and names.zoneIdByKey[placeKey] then
        zoneId = names.zoneIdByKey[placeKey] -- the one place said is a zone, and no pin: no city
    else
        city = place
    end
    if city then
        city = WithoutRefuge(city)
    end
    -- A zone still missing comes from the place's own map, where maps of that name share one
    -- zone; and for a refuge whose map carries no zone, from its city's ("Lilmoth" is in Murkmire).
    if not zoneId then
        local parent = placeKey and names.namedParentByKey[placeKey] or nil
        if not (parent and names.zoneNameById[parent]) and city then
            parent = names.namedParentByKey[Key(city)]
        end
        if parent and names.zoneNameById[parent] then
            zoneId = parent
        end
    end
    record.city = city
    record.zoneId = zoneId
    record.zone = zoneId and names.zoneNameById[zoneId] or zone
end

local WEEK = 7 * 86400

---The trader week is judged per entry, not by whether Smart Trader has cleared its cache yet: a
---player logged in across the Tuesday flip keeps last week's entries until his next loading
---screen, and `/st scan` past the cache's time moves that time on without clearing. A place is of
---this week when it was gathered since the last flip; an entry 2.1.91 wrote carries no time, and
---for it the cache's own time speaks: `nextFlipTime` lies past the coming flip (it is that flip
---plus 15 to 30 minutes) only when the cache was cleared after the last one, or moved on by a
---`/st scan`, which for that reason gives such an entry the time 0 (ScanActions.StartFullScan).
---@param entry table
---@param savedVars table
---@param comingFlip number
---@return boolean
local function IsOfThisWeek(entry, savedVars, comingFlip)
    if not Clean(entry.traderName) then -- a name of nothing but a mark or spaces is no trader
        return false
    end
    local locationTime = entry.locationTime
    if type(locationTime) == "number" then
        -- Since the last flip and before the coming one: a time at or past the coming flip (a
        -- clock that ran ahead, odd data) would otherwise count in every week until it is reached.
        return locationTime >= comingFlip - WEEK and locationTime < comingFlip
    end
    local nextFlipTime = savedVars.nextFlipTime
    return type(nextFlipTime) == "number" and nextFlipTime > comingFlip
end

---Fill `record` (empty on entry) from one saved entry. Plain values only.
---@param record table
---@param guildId number
---@param entry table
---@param savedVars table
---@param comingFlip number
local function Fill(record, guildId, entry, savedVars, comingFlip)
    record.guildId = guildId
    record.guildName = Text(entry.guildName)

    -- The size as Smart Trader classes the member count (GuildUtils.ConvertMemberCountToSize):
    -- under 50, under 150, under 300, 300 and up. An entry learnt at a kiosk has no count.
    local memberCount = entry.memberCount
    local size = nil
    if type(memberCount) == "number" and memberCount > 0 then
        record.memberCount = memberCount
        size = (memberCount < 50 and 1) or (memberCount < 150 and 2) or (memberCount < 300 and 3) or 4
    elseif SIZE_NAMES[entry.size] then
        size = entry.size
    end
    record.size = size
    record.sizeName = size and SIZE_NAMES[size] or nil

    -- The trader hired this trader week. Unknown is said as unknown: never last week's place.
    if not IsOfThisWeek(entry, savedVars, comingFlip) then
        record.traderKnown = false
        return
    end
    record.traderKnown = true
    record.traderName = Clean(entry.traderName)
    record.validUntil = comingFlip
    if type(entry.locationTime) == "number" then
        record.gatheredAt = entry.locationTime
    end
    local source = entry.locationSource
    if source == "finder" or source == "kiosk" then
        record.source = source
    end
    local kioskText = KioskTextOf(entry, record.traderName)
    record.kioskText = kioskText
    FillPlace(record, entry, record.traderName, kioskText)
end

---The world's name goes in upper case: GuildUtils looks for a capital "EU" in it, and a world
---named "PS4live-eu" would else be reckoned at the North American hour, five hours of every
---Tuesday giving last week's place as this week's. (Smart Trader's own clearing still asks with
---the name as it is: when it clears and scans is not this file's to change.)
---@return number comingFlip The coming trader flip: Tuesday 19:00 UTC, 14:00 UTC on a European world
local function ComingFlip()
    local world = GetWorldName()
    return SmartTrader.GuildUtils.GetNextTraderFlipTime(type(world) == "string" and string.upper(world) or world, GetTimeStamp())
end

---@param into any The caller's own table to fill, or anything else for a new one
---@return table|nil emptied `into`, emptied, when it is a table
local function Emptied(into)
    if type(into) ~= "table" then
        return nil
    end
    for key in pairs(into) do
        into[key] = nil
    end
    return into
end

-- ---------------------------------------------------------------------------
-- The functions
-- ---------------------------------------------------------------------------

API.IsReady = Guarded("IsReady", function()
    return SavedVars() ~= nil
end, false)

API.IsScanning = Guarded("IsScanning", function()
    local state = SmartTrader.state
    local scanState = type(state) == "table" and state.scanState or nil
    -- A scan the player stopped keeps `active` set (ScanActions.CancelScan); no answer follows it.
    return type(scanState) == "table" and scanState.active == true and scanState.cancelled ~= true
end, false)

API.GetGuildById = Guarded("GetGuildById", function(guildId, into)
    into = Emptied(into) -- emptied whatever the answer: a table left holding the last guild would be read as this one
    local savedVars = SavedVars()
    local guilds = Guilds()
    if not guilds or type(guildId) ~= "number" then
        return nil
    end
    local entry = guilds[guildId]
    if type(entry) ~= "table" then
        return nil
    end
    local record = into or {}
    Fill(record, guildId, entry, savedVars, ComingFlip())
    return record
end, nil)

API.GetGuildByName = Guarded("GetGuildByName", function(guildName, into)
    into = Emptied(into)
    local savedVars = SavedVars()
    local guilds = Guilds()
    local name = Clean(guildName)
    if not guilds or not name then
        return nil
    end
    -- The game keeps guild names unique, but an entry outlives its guild: of entries sharing the
    -- name, the one whose trader is known this week, then the later gathered, then the higher id.
    local comingFlip = ComingFlip()
    local bestId, bestEntry, bestKnown, bestTime = nil, nil, false, 0
    for guildId, entry in pairs(guilds) do
        -- The held name as it is first; cleaned only where it is longer than the name asked for
        -- (a ^ mark, outer spaces): a lookup then costs no string work per guild held.
        local held = type(entry) == "table" and entry.guildName or nil
        if type(guildId) == "number" and type(held) == "string" and (held == name or (#held > #name and Clean(held) == name)) then
            local known = IsOfThisWeek(entry, savedVars, comingFlip)
            local time = known and type(entry.locationTime) == "number" and entry.locationTime or 0
            if not bestId or (known and not bestKnown)
                or (known == bestKnown and (time > bestTime or (time == bestTime and guildId > bestId))) then
                bestId, bestEntry, bestKnown, bestTime = guildId, entry, known, time
            end
        end
    end
    if not bestId then
        return nil
    end
    local record = into or {}
    Fill(record, bestId, bestEntry, savedVars, comingFlip)
    return record
end, nil)

API.GetGuildCount = Guarded("GetGuildCount", function()
    local guilds = Guilds()
    local count = 0
    if guilds then
        for guildId, entry in pairs(guilds) do
            if type(guildId) == "number" and type(entry) == "table" then
                count = count + 1
            end
        end
    end
    return count
end, 0)

API.NextGuildId = Guarded("NextGuildId", function(previousGuildId)
    local guilds = Guilds()
    if not guilds then
        return nil
    end
    -- `next` throws on a key the table does not hold: an id from before the guilds were emptied
    -- (/st clear swaps the table) ends the walk instead.
    if previousGuildId ~= nil and guilds[previousGuildId] == nil then
        return nil
    end
    local guildId, entry = next(guilds, previousGuildId)
    while guildId ~= nil and not (type(guildId) == "number" and type(entry) == "table") do
        guildId, entry = next(guilds, guildId)
    end
    return guildId
end, nil)

-- ---------------------------------------------------------------------------
-- Callbacks: a consumer is told when what it read has changed
-- ---------------------------------------------------------------------------
-- fn(reason, guildId). Reasons: "scan" (a Guild Finder scan of Smart Trader's ended, was stopped or
-- was refused a search by the game, or a search of the player's own was gathered), "flip" (the Tuesday clearing emptied the places),
-- "clear" (everything was emptied), "kiosk" (one guild's place was learnt by looking at its
-- trader; guildId says which). Callbacks run in the order their keys were registered; a key
-- registered again while held keeps its place, one registered again after its removal goes last.

local callbackKeys, callbackFunctions, callbackCount = {}, {}, 0
local callbackFailed = {}
local firing, removedWhileFiring = 0, false -- rounds of callbacks running now; one was removed meanwhile

---Close the gaps removed callbacks left, so the list is as long as the callbacks it holds. Never
---while a round is running: a slot moving under the round would skip a callback or call one twice.
local function Compact()
    local kept = 0
    for slot = 1, callbackCount do
        if callbackFunctions[slot] then
            kept = kept + 1
            callbackKeys[kept], callbackFunctions[kept] = callbackKeys[slot], callbackFunctions[slot]
        end
    end
    for slot = kept + 1, callbackCount do
        callbackKeys[slot], callbackFunctions[slot] = nil, nil
    end
    callbackCount = kept
end

---@param key any
---@return integer|nil slot
local function SlotOf(key)
    for slot = 1, callbackCount do
        if callbackKeys[slot] == key and callbackFunctions[slot] then
            return slot
        end
    end
    return nil
end

API.RegisterCallback = Guarded("RegisterCallback", function(key, callback)
    if not Text(key) or type(callback) ~= "function" then
        return false
    end
    local slot = SlotOf(key)
    if not slot then
        callbackCount = callbackCount + 1
        slot = callbackCount
    end
    callbackKeys[slot], callbackFunctions[slot] = key, callback
    return true
end, false)

API.UnregisterCallback = Guarded("UnregisterCallback", function(key)
    local slot = SlotOf(key)
    if not slot then
        return false
    end
    callbackFunctions[slot] = false
    if firing == 0 then
        Compact()
    else
        removedWhileFiring = true
    end
    return true
end, false)

---Tell every registered callback. Called by the single lines in GuildActions and ScanActions
---that follow a change; not part of the API (it sits on SmartTrader, not on SmartTrader.API).
---Each callback runs inside pcall: a consumer's error neither reaches Smart Trader's own work
---nor keeps the callbacks after it from running. Its first error is logged under its key.
---@param reason string
---@param guildId number|nil
function SmartTrader.FireAPICallbacks(reason, guildId)
    firing = firing + 1
    for slot = 1, callbackCount do -- the count as the round begins: one registered meanwhile waits for the next change
        local callback = callbackFunctions[slot]
        if callback then
            local ok, err = pcall(callback, reason, guildId)
            if not ok and not callbackFailed[callbackKeys[slot]] then
                callbackFailed[callbackKeys[slot]] = true
                Report("callback " .. tostring(callbackKeys[slot]), err)
            end
        end
    end
    firing = firing - 1
    if firing == 0 and removedWhileFiring then
        removedWhileFiring = false
        Compact()
    end
end

SmartTrader.API = API
