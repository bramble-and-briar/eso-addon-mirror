-- ReconstructedGearFixJunkActions.lua: reconstructed gear is never left junk
--
-- The only thing this add-on changes in the game is SetItemIsJunk(bag, slot, false) on a reconstructed item.
--
-- Another add-on marks junk from its own handler of the same slot event, before or after ours, and may mark
-- twice in one go. So junk seen is cleared a moment later, once per slot, and an item that arrives clean is
-- looked at again a few times in case the marking raises no event.
local JunkActions = {}

local Log = ReconstructedGearFix.Log
local JunkUtils = ReconstructedGearFix.JunkUtils

local SETTLE_MS = 100                        -- from junk seen to the clear: the other add-on's handler is done
local APPLY_MS = 1000                        -- from the clear to reading it back: the game has applied it
local RECHECK_MS = { 250, 1000, 3000 }       -- looks at an item after it arrived clean
local SUMMARY_MS = 5000                      -- from a pass to its summary: every try of it has ended
local NAMED_IN_SUMMARY = 3

local inHand = {}      -- "bag:slot" -> true, from junk seen to the clear read back
local tries = {}       -- item id -> { count, at }, the last try at it
local leftAlone = {}   -- item id -> true, its tries used up in this UI load
local arrivedAt = {}   -- item id -> ms, for the log
local clearedCount = 0

local function itemId(bagId, slotIndex)
    local id = GetItemUniqueId(bagId, slotIndex)
    return id and Id64ToString(id)
end

local function readState(bagId, slotIndex)
    return { junk = IsItemJunk(bagId, slotIndex), lockable = CanItemBePlayerLocked(bagId, slotIndex) }
end

local function itemText(bagId, slotIndex)
    local name = GetItemName(bagId, slotIndex):gsub("%^.*$", "")
    return string.format("%s %s bag %d slot %d", name, GetItemLink(bagId, slotIndex, LINK_STYLE_BRACKETS), bagId, slotIndex)
end

local function later(label, ms, fn)
    zo_callLater(Log.Guard(label, fn), ms)
end

local tryClear

---Read a clear back, log what it showed, and try again while the item is still junk.
local function readBack(bagId, slotIndex, id, text, why, count, before)
    inHand[bagId .. ":" .. slotIndex] = nil
    if itemId(bagId, slotIndex) ~= id then
        Log.Line(string.format("clear: %s | %s, try %d | before: %s | it left the slot before it could be read back",
            text, why, count, JunkUtils.StateText(before)))
        -- A mark on whatever took the slot meanwhile was passed over while the slot was in hand.
        tryClear(bagId, slotIndex, "marked junk while the slot's last item was read back")
        return
    end
    local after = readState(bagId, slotIndex)
    if not after.junk then
        clearedCount = clearedCount + 1
    end
    Log.Line(string.format("clear: %s | %s, try %d | before: %s | %d ms after: %s | %s", text, why, count,
        JunkUtils.StateText(before), APPLY_MS, JunkUtils.StateText(after), JunkUtils.Verdict(before, after)))
    if after.junk then
        tryClear(bagId, slotIndex, why)
    end
end

---Clear the junk flag of a reconstructed item, unless its tries are used up.
function tryClear(bagId, slotIndex, why)
    if not IsItemReconstructed(bagId, slotIndex) or not IsItemJunk(bagId, slotIndex) then
        return
    end
    local id = itemId(bagId, slotIndex)
    if not id or leftAlone[id] then
        return
    end
    local now = GetGameTimeMilliseconds()
    local text = itemText(bagId, slotIndex)
    local count = JunkUtils.NextTry(tries[id], now)
    if not count then
        leftAlone[id] = true
        Log.Line(string.format("STOPPED: %s | junk again after %d clears, left as junk until the next UI load: another add-on keeps marking it, or the game refuses the clear",
            text, JunkUtils.MAX_TRIES))
        return
    end
    tries[id] = { count = count, at = now }
    local before = readState(bagId, slotIndex)
    -- In hand before the call: the clear itself raises a slot update.
    inHand[bagId .. ":" .. slotIndex] = true
    SetItemIsJunk(bagId, slotIndex, false)
    later("read back", APPLY_MS, function() readBack(bagId, slotIndex, id, text, why, count, before) end)
end

---Junk was seen on a reconstructed item: clear it once the frame's other handlers are done.
local function clearSoon(bagId, slotIndex, why)
    local slot = bagId .. ":" .. slotIndex
    if inHand[slot] then
        return
    end
    inHand[slot] = true
    later("clear", SETTLE_MS, function()
        inHand[slot] = nil
        tryClear(bagId, slotIndex, why)
    end)
end

---Look at an item that arrived clean a few more times, then log that it stayed clean.
local function watchArrival(bagId, slotIndex, id)
    for look, ms in ipairs(RECHECK_MS) do
        later("arrival look", ms, function()
            if itemId(bagId, slotIndex) ~= id then
                return
            end
            if IsItemJunk(bagId, slotIndex) then
                clearSoon(bagId, slotIndex, string.format("found junk %d ms after it arrived, by a look", ms))
            elseif look == #RECHECK_MS and not tries[id] then
                Log.Line(string.format("arrival: %s | not marked junk within %d ms | %s",
                    itemText(bagId, slotIndex), ms, JunkUtils.StateText(readState(bagId, slotIndex))))
            end
        end)
    end
end

---EVENT_INVENTORY_SINGLE_SLOT_UPDATE, backpack only.
function JunkActions.OnSlotUpdate(_eventId, bagId, slotIndex, isNewItem)
    if not IsItemReconstructed(bagId, slotIndex) then
        return
    end
    local id = itemId(bagId, slotIndex)
    if not id then
        return
    end
    if isNewItem then
        arrivedAt[id] = GetGameTimeMilliseconds()
    end
    if IsItemJunk(bagId, slotIndex) then
        local why = "marked junk while in the bag"
        if arrivedAt[id] then
            why = string.format("marked junk %d ms after it arrived", GetGameTimeMilliseconds() - arrivedAt[id])
        end
        clearSoon(bagId, slotIndex, why)
    elseif isNewItem then
        watchArrival(bagId, slotIndex, id)
    end
end

---Count a bag's reconstructed gear, handing each junk piece to onJunk where one is given.
local function countBag(bagId, onJunk)
    local counts = { gear = 0, junk = 0, blocked = 0, names = {} }
    for slotIndex in ZO_IterateBagSlots(bagId) do
        if IsItemReconstructed(bagId, slotIndex) then
            counts.gear = counts.gear + 1
            local state = readState(bagId, slotIndex)
            if state.junk then
                counts.junk = counts.junk + 1
                if onJunk then
                    onJunk(bagId, slotIndex)
                end
            elseif not state.lockable then
                counts.blocked = counts.blocked + 1
                if #counts.names < NAMED_IN_SUMMARY then
                    counts.names[#counts.names + 1] = itemText(bagId, slotIndex)
                end
            end
        end
    end
    return counts
end

local function blockedText(counts)
    local text = string.format("%d not junk and still not lockable", counts.blocked)
    if #counts.names > 0 then
        text = text .. " (" .. table.concat(counts.names, "; ") .. ")"
    end
    return text
end

---One pass over some bags: clear what is junk, then log what was found and what became of it.
---@param why string
---@param bagIds number[]
---@param withWorn boolean|nil Also log worn gear, which is read and never changed
function JunkActions.Pass(why, bagIds, withWorn)
    local clearedBefore = clearedCount
    local gear, junk = 0, 0
    for _, bagId in ipairs(bagIds) do
        local counts = countBag(bagId, function(bag, slot) clearSoon(bag, slot, "found by the pass at " .. why) end)
        gear, junk = gear + counts.gear, junk + counts.junk
    end
    later("summary", SUMMARY_MS, function()
        local parts = { string.format("pass at %s: %d reconstructed, %d were junk, %d cleared", why, gear, junk,
            clearedCount - clearedBefore) }
        for _, bagId in ipairs(bagIds) do
            local now = countBag(bagId)
            parts[#parts + 1] = string.format("bag %d now: %d junk, %s", bagId, now.junk, blockedText(now))
        end
        if withWorn then
            local worn = countBag(BAG_WORN)
            parts[#parts + 1] = string.format("worn (only read): %d reconstructed, %d junk, %s", worn.gear, worn.junk, blockedText(worn))
        end
        Log.Line(table.concat(parts, " | "))
    end)
end

---EVENT_OPEN_BANK: the game's own keyboard screen clears junk on a bank item here, so this does as well.
function JunkActions.OnOpenBank(_eventId, bankBag)
    if bankBag == BAG_BANK then
        JunkActions.Pass("bank opening", { BAG_BANK, BAG_SUBSCRIBER_BANK })
    elseif IsHouseBankBag(bankBag) then
        JunkActions.Pass("house storage opening", { bankBag })
    end
end

ReconstructedGearFix.JunkActions = JunkActions
