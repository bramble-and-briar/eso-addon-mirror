-- GuildSalesLedgerPastUtils.lua: the packing of where each guild's trader stood in the trader weeks before this one
-- (gsl-scans2, 2026-12-08). Pure functions over the saved record; PlaceActions notes, rolls and reads it.
--
-- James, 2026-12-08 about 19:05: "As I'm browsing around, I'm looking at the scans. I think it would be nice to see, on
-- a guild, where the previous locations were, at least for a while. I don't know how many weeks back is relevant, maybe
-- 4 weeks back or something. I don't really know. If it's cheap, you could hold more of them too. I think that would be
-- nice to see, probably on the tooltip, not in the table, obviously."
--
-- The record (world.pastStands): { v = 2, week = <the newest week held>, places = { "Mournhold/Deshaan", ... },
-- guilds = { [guildId] = "p1,p2,...,pN" } }. It is self-contained (fix-gate-2 R1, 2026-12-08): a value is a place's
-- number in the record's OWN list of places, each place once, kept as the tooltip words it (`city or refuge/zone`:
-- "Mournhold Outlaws Refuge/Deshaan", "/Bleakrock Isle"), so nothing outside the record can change what a number
-- means: a Forget of an older build or a stands table remade begins the stands' list again and leaves this one as it
-- is. (Through 083e0d91 the numbers pointed into the stands' list, v = 1; that build was never released, so no record of
-- that form was ever on his console and there is no older form to read: a v = 1 record is out of shape, refused whole.)
-- A place no kept week points at any more is dropped from the list when a week rolls out, the numbers renumbered in
-- the same step (PlaceActions' load work, built beside the record and put in its place whole).
-- A week is named by its start (the game's turnover, Place.WeekStart) as a number of weeks since 1970 (PastUtils.Idx),
-- so an entry never slides when a week is skipped. A guild's entry is its weeks newest first, comma-separated: position
-- 1 is the record's `week`, position k the week k-1 before it. A value is a place's number in the record's own list of
-- places (`places`), and nothing (an empty field) for a week of which nothing is known (no stand on
-- record: the add-on cannot know a guild held no trader, so no such value is written); empty fields at the end are left
-- off. WEEKS weeks before the newest are
-- kept: 9 positions at most, so an entry is at most 9 * 6 bytes long (~3 at 300 guilds).
local GSL = GuildSalesLedger

local PastUtils = {}

PastUtils.VERSION = 2
PastUtils.WEEKS = 8                 -- the trader weeks kept before this one: the one figure to change for more
local WEEK = 7 * 86400
local MOST_BYTES = 1800             -- no saved string may reach it (the console's save; a corrupt save rolls back)

---@param start integer a trader week's start (seconds since 1970)
---@return integer the week's number: whole weeks since 1970, rounded (a turnover a few minutes off names the same week)
function PastUtils.Idx(start)
    return math.floor(start / WEEK + 0.5)
end

local SLACK = 6 * 3600              -- a stand's `since` stands at its week's flip by Smart Trader's clock: hours either side

---The week a stand kept was noted in: its `since` sits at Smart Trader's flip of that week (Place.NoteStand), which may
---stand a little before the game's turnover, so a `since` within SLACK before a turnover is of the week it begins.
---@param since integer
---@param start integer this week's start (the game's turnover)
---@param current integer this week's number (Idx(start))
---@return integer the week's number
function PastUtils.WeekOf(since, start, current)
    local t = since + SLACK
    if t >= start then
        return current
    end
    return current - 1 - math.floor((start - t - 1) / WEEK)
end

---The value at one position of an entry, read byte by byte (no text made).
---@param text string|nil
---@param pos integer 1 = the record's week
---@return integer|nil the place's number; nil where nothing is known
function PastUtils.Get(text, pos)
    if type(text) ~= "string" then
        return nil
    end
    local at, number, digits = 1, 0, false
    for index = 1, #text do
        local byte = string.byte(text, index)
        if byte == 44 then              -- ","
            if at == pos then
                return digits and number or nil
            end
            at, number, digits = at + 1, 0, false
        elseif at == pos and byte >= 48 and byte <= 57 then
            number, digits = number * 10 + byte - 48, true
        end
    end
    if at == pos and digits then
        return number
    end
    return nil
end

---An entry with one position set (positions past the WEEKS kept are dropped; empty ones at the end left off).
---@param text string|nil
---@param pos integer
---@param value integer|nil nil: nothing known
---@return string
function PastUtils.Set(text, pos, value)
    local values, count = {}, 0
    local most = PastUtils.WEEKS + 1
    if type(text) == "string" then
        for field in string.gmatch(text .. ",", "([^,]*),") do
            count = count + 1
            values[count] = field
        end
    end
    for index = count + 1, pos do
        values[index] = ""
    end
    if pos > count then
        count = pos
    end
    values[pos] = value and tostring(value) or ""
    if count > most then
        count = most
    end
    while count > 0 and values[count] == "" do
        count = count - 1
    end
    return table.concat(values, ",", 1, count)
end

local carried = {}       -- (Carry's fields, one table reused)

---An entry moved on by `shift` weeks (each week passed, an unknown week in front; those older than WEEKS dropped), each
---place renumbered (`renumber(old) -> new`, a place of the new list). A week skipped reads unknown, never shifted.
---@param text string an entry in shape (EntryOk)
---@param shift integer weeks passed (0: renumbered only)
---@param renumber fun(old: integer): integer
---@return string|nil the entry; nil where no week of it is left
function PastUtils.Carry(text, shift, renumber)
    local most = PastUtils.WEEKS + 1
    local count, last = 0, 0
    for index = 1, shift do
        count = count + 1
        carried[count] = ""
    end
    local number, digits = 0, false
    local pos = 1
    for index = 1, #text + 1 do
        local byte = string.byte(text, index) or 44
        if byte == 44 then
            if shift + pos > most then
                break
            end
            count = count + 1
            if digits then
                carried[count], last = tostring(renumber(number)), count
            else
                carried[count] = ""
            end
            pos, number, digits = pos + 1, 0, false
        else
            number, digits = number * 10 + byte - 48, true
        end
    end
    local out = last > 0 and table.concat(carried, ",", 1, last) or nil
    for index = 1, count do
        carried[index] = nil
    end
    return out
end

---@param text string|nil an entry
---@return integer how many weeks back its oldest known week lies (0: none before the record's own week)
function PastUtils.Depth(text)
    if type(text) ~= "string" then
        return 0
    end
    local pos, deepest = 1, 0
    for index = 1, #text do
        local byte = string.byte(text, index)
        if byte == 44 then
            pos = pos + 1
        elseif pos > 1 and byte >= 48 and byte <= 57 then
            deepest = pos - 1
        end
    end
    return deepest
end

---The record's frame: its version, week, list of places (text, numbered 1..n with no hole) and table of entries.
---@param record any
---@return boolean ok
---@return string|nil why not
---@return integer|nil the number of places
function PastUtils.ShapeHead(record)
    if type(record) ~= "table" then
        return false, "not a table"
    end
    if record.v ~= PastUtils.VERSION then
        return false, "version " .. tostring(record.v)
    end
    if type(record.week) ~= "number" or record.week ~= math.floor(record.week) or record.week <= 0 then
        return false, "week " .. tostring(record.week)
    end
    if type(record.guilds) ~= "table" then
        return false, "guilds " .. type(record.guilds)
    end
    if type(record.places) ~= "table" then
        return false, "places " .. type(record.places)
    end
    local count = 0
    for key, place in pairs(record.places) do
        if type(key) ~= "number" or type(place) ~= "string" or #place >= MOST_BYTES or not string.find(place, "^[^/]*/[^/]*$") then
            return false, "the place keyed " .. tostring(key)
        end
        count = count + 1
    end
    for index = 1, count do
        if record.places[index] == nil then
            return false, "a hole in the places at " .. index
        end
    end
    return true, nil, count
end

---One entry: keyed by a number, text of digits and commas under 1,800 bytes, at most WEEKS + 1 weeks, each value a
---place of the record's list (1..places).
---@param guildId any
---@param text any
---@param places integer
---@return boolean ok
---@return string|nil why not
function PastUtils.EntryOk(guildId, text, places)
    if type(guildId) ~= "number" or type(text) ~= "string" then
        return false, "an entry keyed " .. tostring(guildId) .. " of " .. type(text)
    end
    if #text >= MOST_BYTES or not string.find(text, "^[%d,]*$") then
        return false, "the entry of guild " .. tostring(guildId)
    end
    local weeks, number, digits = 1, 0, false
    for index = 1, #text + 1 do
        local byte = string.byte(text, index) or 44
        if byte == 44 then
            if digits and (number < 1 or number > places) then
                return false, "the entry of guild " .. tostring(guildId) .. " names place " .. number .. " of " .. places
            end
            if index <= #text then
                weeks = weeks + 1
            end
            number, digits = 0, false
        else
            number, digits = number * 10 + byte - 48, true
        end
    end
    if weeks > PastUtils.WEEKS + 1 then
        return false, "the entry of guild " .. tostring(guildId) .. " holds " .. weeks .. " weeks"
    end
    return true, nil
end

---@param record any
---@return boolean ok
---@return string|nil why not
function PastUtils.Shape(record)
    local ok, why, places = PastUtils.ShapeHead(record)
    if not ok then
        return false, why
    end
    for guildId, text in pairs(record.guilds) do
        ok, why = PastUtils.EntryOk(guildId, text, places)
        if not ok then
            return false, why
        end
    end
    return true, nil
end

---@param city string|nil
---@param zone string|nil
---@return string a place as the record keeps it: "Mournhold/Deshaan", "/Bleakrock Isle"
function PastUtils.PlaceOf(city, zone)
    return (city or "") .. "/" .. (zone or "")
end

---@param place string|nil a place of the record's list
---@return string|nil its word for the tooltip: the city (or the refuge's own name), else the zone
function PastUtils.PlaceWord(place)
    if type(place) ~= "string" then
        return nil
    end
    local slash = string.find(place, "/", 1, true)
    if not slash then
        return nil
    end
    if slash > 1 then
        return string.sub(place, 1, slash - 1)
    end
    return slash < #place and string.sub(place, slash + 1) or nil
end

---@param record table
---@return integer about how many bytes the record takes in the saved variables file (a line a guild and a place, as
---StandsBytes reckons)
function PastUtils.Bytes(record)
    local bytes = 60
    for _, text in pairs(record.guilds) do
        bytes = bytes + #text + 20
    end
    for _, place in pairs(type(record.places) == "table" and record.places or {}) do
        bytes = bytes + (type(place) == "string" and #place or 0) + 12
    end
    return bytes
end

---@param weeks integer
---@return string "1w"
local function Ago(weeks)
    return weeks .. "w"
end

---The tooltip's block: the weeks before this one, newest first, a run of weeks at one place folded into a range, the
---unknown left out. Reads one entry, at most WEEKS + 1 positions.
---@param text string|nil the guild's entry
---@param shift integer weeks between the record's week and this one (0 once the load has moved this week in; -1 for a
---record a week ahead of the clock, whose position 2 is this week)
---@param wordOf fun(place: integer): string|nil a place's words (nil: not known, read as unknown)
---@return string|nil "Before: Mournhold 1w, Wayrest 2w-3w, Elden Root 5w"; nil where no earlier week is known
function PastUtils.BeforeLine(text, shift, wordOf)
    if type(text) ~= "string" or text == "" then
        return nil
    end
    local parts = nil
    local runWord, runFrom, runTo = nil, nil, nil
    local function close()
        if runWord then
            parts = parts or {}
            parts[#parts + 1] = runWord .. " " .. (runFrom == runTo and Ago(runFrom) or (Ago(runFrom) .. "-" .. Ago(runTo)))
        end
    end
    for pos = 1, PastUtils.WEEKS + 1 do
        local ago = shift + pos - 1
        if ago > PastUtils.WEEKS then
            break
        end
        if ago >= 1 then
            local value = PastUtils.Get(text, pos)
            local word = nil
            if value then
                word = wordOf(value)
            end
            if word and word == runWord and runTo == ago - 1 then
                runTo = ago
            else
                close()
                runWord, runFrom, runTo = word, ago, ago
            end
        end
    end
    close()
    return parts and ("Before: " .. table.concat(parts, ", ")) or nil
end

GSL.PastUtils = PastUtils
-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("PastUtils")
end
