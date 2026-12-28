-- ReconstructedGearFixJunkUtils.lua: when to try again, and what a log line says (pure)
local JunkUtils = {}

-- Clears of one item in one contest with another add-on, before it is left alone for the UI load.
JunkUtils.MAX_TRIES = 3
-- A clear that held this long was a success, so junk after it is a new event and not the same contest.
-- AutoLoot+ marks the whole bag at every visit to a deconstruction station ("decon and junk"): a count over
-- the whole UI load would run out after three visits and leave the gear to be sold.
JunkUtils.CONTEST_MS = 10000

---The number of the next try at an item, or nil when its tries are used up.
---@param last {count: number, at: number}|nil The last try at it
---@param nowMs number
---@return number|nil
function JunkUtils.NextTry(last, nowMs)
    if not last or nowMs - last.at > JunkUtils.CONTEST_MS then
        return 1
    end
    if last.count >= JunkUtils.MAX_TRIES then
        return nil
    end
    return last.count + 1
end

local function yesNo(value)
    return value and "yes" or "no"
end

---@param state {junk: boolean, lockable: boolean}
---@return string
function JunkUtils.StateText(state)
    return string.format("junk=%s lockable=%s", yesNo(state.junk), yesNo(state.lockable))
end

---What a clear showed about junk and Lock, in words.
---@param before {junk: boolean, lockable: boolean}
---@param after {junk: boolean, lockable: boolean}
---@return string
function JunkUtils.Verdict(before, after)
    if after.junk then
        return "NOT CLEARED: it is still junk, or junk again"
    elseif not before.lockable and after.lockable then
        return "CLEARED, and Lock is back: junk was what blocked it"
    elseif not before.lockable then
        return "CLEARED, but Lock is still off: something other than junk blocks it"
    elseif after.lockable then
        return "CLEARED, and it could be locked while it was junk: junk does not block Lock"
    end
    return "CLEARED, but Lock went off with the clear"
end

ReconstructedGearFix.JunkUtils = JunkUtils
