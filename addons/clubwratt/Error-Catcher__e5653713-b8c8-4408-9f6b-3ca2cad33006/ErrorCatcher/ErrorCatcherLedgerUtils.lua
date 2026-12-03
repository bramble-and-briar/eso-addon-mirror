-- ErrorCatcherLedgerUtils.lua: where the add-on pool changed, counted and worded (pure)
--
-- The game gives one pool figure for every add-on together, so a pool that climbs over an hour names nobody.
-- What can be told is where the player was while it climbed and what happened then: the ledger keeps the
-- pool's change by scene (the HUD, the inventory, the map, a loading screen with the arrival after it), and
-- a line for each stretch in which the pool rose carries the scenes of that stretch and how often each of a
-- few game events came in it. A climb that follows one screen or one kind of event narrows down whose it is.
local LedgerUtils = {}

-- The stretch from leaving a zone to some seconds after arriving in the next: every add-on works at once.
LedgerUtils.ARRIVAL = "(loading and arrival)"
-- A stretch between one scene leaving and no other showing.
LedgerUtils.BETWEEN = "(between scenes)"
-- Scenes past the cap are counted together.
LedgerUtils.OTHER = "(other scenes)"
-- Scenes kept by name.
LedgerUtils.MAX_PLACES = 40
-- The pool this far above the last line written, a minute or more after it, is a line.
LedgerUtils.RISE_MB = 0.5
-- A whole minute this far below the last line written is one too, and change is counted anew from there.
LedgerUtils.FALL_MB = 2
LedgerUtils.LINE_SECONDS = 60
-- Scenes named in a listing, and the change one has to show to be named.
LedgerUtils.MAX_NAMED = 8
LedgerUtils.MIN_NAMED_MB = 0.3
-- The add-ons that showed a scene are kept in this many characters.
LedgerUtils.MAX_BY_CHARS = 60

LedgerUtils.REASON_RISE = "rise"
LedgerUtils.REASON_FALL = "fall"

---@param megabytes number
---@return string
local function Signed(megabytes)
    return string.format("%s%.1f", megabytes >= 0 and "+" or "", megabytes)
end
LedgerUtils.Signed = Signed

---The entry of a scene, made when it is not there yet; past the cap, the one every further scene shares.
---@param places table<string, ErrorCatcherLedgerPlace>
---@param name string
---@return ErrorCatcherLedgerPlace
function LedgerUtils.Place(places, name)
    local place = places[name]
    if place then
        return place
    end
    local kept = 0
    for _ in pairs(places) do
        kept = kept + 1
    end
    if kept >= LedgerUtils.MAX_PLACES and name ~= LedgerUtils.OTHER then
        return LedgerUtils.Place(places, LedgerUtils.OTHER)
    end
    place = { mb = 0, heap = 0, s = 0, n = 0 }
    places[name] = place
    return place
end

---Count a stretch to a scene.
---@param places table<string, ErrorCatcherLedgerPlace>
---@param name string
---@param megabytes number What the pool did over it
---@param heap number What the Lua heap did
---@param seconds number
function LedgerUtils.Add(places, name, megabytes, heap, seconds)
    local place = LedgerUtils.Place(places, name)
    place.mb, place.heap, place.s = place.mb + megabytes, place.heap + heap, place.s + seconds
end

---Let go of every entry: the cap on scenes kept by name then counts anew.
---@param places table<string, ErrorCatcherLedgerPlace>
function LedgerUtils.Clear(places)
    for name in pairs(places) do
        places[name] = nil
    end
end

---Why a reading is worth a line of its own; nil when it is not.
---@param used number The pool now
---@param rangeHigh number The highest reading of the last minute
---@param marked number The pool at the last line written
---@param elapsed number Seconds since that line
---@return string|nil reason
function LedgerUtils.Reason(used, rangeHigh, marked, elapsed)
    if elapsed < LedgerUtils.LINE_SECONDS then
        return nil
    end
    if used >= marked + LedgerUtils.RISE_MB then
        return LedgerUtils.REASON_RISE
    end
    if rangeHigh <= marked - LedgerUtils.FALL_MB then
        return LedgerUtils.REASON_FALL
    end
    return nil
end

---@param seconds number
---@return string
local function Span(seconds)
    return ErrorCatcher.SessionUtils.Span(seconds)
end

---Whether a key and its value are a scene's entry: a saved record can hold whatever.
---@param name any
---@param place any
---@return boolean
local function IsEntry(name, place)
    return type(name) == "string" and type(place) == "table" and type(place.mb) == "number" and type(place.s) == "number"
end

---The scenes of a ledger, the one the pool rose most in first, as words. Anything that is no entry (a
---saved record can hold whatever) is passed over.
---@param places any name -> entry
---@param maxNamed number
---@param minMB number A scene whose change is smaller either way is summed with the rest
---@return string|nil words nil when nothing was counted
function LedgerUtils.Words(places, maxNamed, minMB)
    if type(places) ~= "table" then
        return nil
    end
    local entries = {}
    for name, place in pairs(places) do
        if IsEntry(name, place) and (place.s > 0 or place.mb ~= 0) then
            entries[#entries + 1] = { name = name, place = place }
        end
    end
    if #entries == 0 then
        return nil
    end
    table.sort(entries, function(left, right)
        if left.place.mb ~= right.place.mb then
            return left.place.mb > right.place.mb
        end
        return left.name < right.name
    end)
    local parts, restCount, restMB, restSeconds = {}, 0, 0, 0
    for _, entry in ipairs(entries) do
        local place = entry.place
        if #parts < maxNamed and math.abs(place.mb) >= minMB then
            local text = string.format("%s %s MB", entry.name, Signed(place.mb))
            if type(place.heap) == "number" then
                text = text .. string.format(" (Lua heap %s)", Signed(place.heap))
            end
            text = text .. " in " .. Span(place.s)
            if type(place.n) == "number" and place.n > 1 then
                text = text .. string.format(" over %d visits", place.n)
            end
            if type(place.by) == "string" then
                text = text .. ", shown from add-on code by " .. place.by
            end
            parts[#parts + 1] = text
        else
            restCount, restMB, restSeconds = restCount + 1, restMB + place.mb, restSeconds + place.s
        end
    end
    if restCount > 0 then
        parts[#parts + 1] = string.format("%d more scene%s %s MB together in %s", restCount, restCount == 1 and "" or "s", Signed(restMB), Span(restSeconds))
    end
    return table.concat(parts, "; ")
end

---What the pool did over every scene of a ledger together.
---@param places any
---@return number megabytes
function LedgerUtils.Total(places)
    local total = 0
    if type(places) == "table" then
        for name, place in pairs(places) do
            if IsEntry(name, place) then
                total = total + place.mb
            end
        end
    end
    return total
end

---How often each counted event came, as words; the ones that did not come are left out.
---@param labels string[] By the index their counts are kept under
---@param counts number[]
---@param extra string[]|nil Further figures, worded already
---@return string
function LedgerUtils.CountWords(labels, counts, extra)
    local parts = {}
    for index, label in ipairs(labels) do
        local count = counts[index]
        if type(count) == "number" and count > 0 then
            parts[#parts + 1] = string.format("%s %d", label, count)
        end
    end
    for _, words in ipairs(extra or {}) do
        parts[#parts + 1] = words
    end
    if #parts == 0 then
        return "none of the counted events"
    end
    return table.concat(parts, ", ")
end

---What a record kept of its ledger, as a line; nil when it kept none.
---@param record ErrorCatcherSessionRecord
---@return string|nil
function LedgerUtils.RecordLine(record)
    local words = LedgerUtils.Words(record.places, LedgerUtils.MAX_NAMED, LedgerUtils.MIN_NAMED_MB)
    if not words then
        return nil
    end
    return string.format("where its add-on pool changed, by scene (%s MB in all, counted from this add-on's load event): %s",
        Signed(LedgerUtils.Total(record.places)), words)
end

ErrorCatcher.LedgerUtils = LedgerUtils
