-- GuildSalesLedgerCaptureUtils.lua: deciding what to read from a guild's trader history (pure).
--
-- The game holds a guild's history as events numbered from 1, newest first, each with an id
-- that only grows with time. It holds them in stretches without holes ("ranges"); between two
-- ranges lie events it has not fetched. The ledger remembers the id ranges it has read
-- (StoreUtils). The work left is whatever the game holds that the ledger has not read, taken
-- newest first, a slice at a time.
local GSL = GuildSalesLedger
local StoreUtils = GSL.StoreUtils

local CaptureUtils = {}

---The first position whose event id is at or below an id (ids fall as positions rise).
---@param numEvents integer
---@param idAt fun(position: integer): number
---@param id number
---@return integer position numEvents + 1 where every event is above the id
function CaptureUtils.FirstAtOrBelow(numEvents, idAt, id)
    local lo, hi = 1, numEvents + 1
    while lo < hi do
        local mid = math.floor((lo + hi) / 2)
        if idAt(mid) <= id then
            hi = mid
        else
            lo = mid + 1
        end
    end
    return lo
end

---The game's ranges as { lo, hi } pairs of event ids, newest first. Where the game names none,
---everything it holds counts as one range.
---@param numRanges integer
---@param rangeAt fun(index: integer): number|nil, number|nil newest id and oldest id of a range
---@param numEvents integer
---@param idAt fun(position: integer): number
---@return table[] ranges
---@return boolean fromGame false where the one range is the fallback
function CaptureUtils.HeldRanges(numRanges, rangeAt, numEvents, idAt)
    local held = {}
    for index = 1, numRanges do
        local newest, oldest = rangeAt(index)
        if newest and oldest and newest > 0 and oldest > 0 and newest >= oldest then
            held[#held + 1] = { lo = oldest, hi = newest }
        end
    end
    if #held > 0 then
        table.sort(held, function(a, b) return a.hi > b.hi end)
        return held, true
    end
    if numEvents > 0 then
        local newest, oldest = idAt(1), idAt(numEvents)
        if newest and oldest and newest >= oldest and oldest > 0 then
            return { { lo = oldest, hi = newest } }, false
        end
    end
    return held, false
end

---The newest stretch of ids the game holds and the ledger has not read.
---@param held table[] HeldRanges'
---@param read number[] the ledger's read ranges (StoreUtils)
---@return number|nil lo nil where nothing is left
---@return number|nil hi
function CaptureUtils.NextStretch(held, read)
    for _, range in ipairs(held) do
        local lo, hi = StoreUtils.NewestGap(read, range.lo, range.hi)
        if lo then
            return lo, hi
        end
    end
    return nil, nil
end

---@param name string|nil an account name as the history gives it
---@return string the same without the leading @, lower case
function CaptureUtils.Account(name)
    return string.lower((string.gsub(tostring(name or ""), "^@", "")))
end

GSL.CaptureUtils = CaptureUtils

-- (What this file took of the add-on pool as it ran, for the code line at load: the root file's GSL.FileRan.)
if GuildSalesLedger.FileRan then
    GuildSalesLedger.FileRan("CaptureUtils")
end
