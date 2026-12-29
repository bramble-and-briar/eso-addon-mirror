-- Fury's Armory Toolset: the quickslot wheel with each variation.
--   Save new and Update keep what sits in each quickslot (potions, food, mementos, anything the
--   wheel holds). Loading the variation puts the same things back in the same slots: an item is
--   taken from your bag (the same kind of item; the exact one first), anything else by its id.
local A = FurysArmory

local CAT = HOTBAR_CATEGORY_QUICKSLOT_WHEEL
local GAP_MS = 150

function A.QuickOn() return A.IsOn() and A.SV().quick == true end

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- { [slot] = { t = action type, id, link (items), n = name } }; an empty slot: { t = ACTION_TYPE_NOTHING }
function A.QuickCapture()
    local out = {}
    for i = 1, ACTION_BAR_UTILITY_BAR_SIZE do
        local t = GetSlotType(i, CAT)
        if t == ACTION_TYPE_ITEM then
            local link = GetSlotItemLink(i, CAT)
            out[i] = { t = t, id = GetItemLinkItemId(link), link = link, n = Clean(GetSlotName(i, CAT)) }
        elseif t ~= ACTION_TYPE_NOTHING then
            out[i] = { t = t, id = GetSlotBoundId(i, CAT), n = Clean(GetSlotName(i, CAT)) }
        else
            out[i] = { t = ACTION_TYPE_NOTHING }
        end
    end
    return out
end

local function SlotMatches(i, q)
    local t = GetSlotType(i, CAT)
    if t ~= q.t then return false end
    if t == ACTION_TYPE_NOTHING then return true end
    if t == ACTION_TYPE_ITEM then return GetItemLinkItemId(GetSlotItemLink(i, CAT)) == q.id end
    return GetSlotBoundId(i, CAT) == q.id
end

function A.QuickKey(quick)
    if not quick then return "" end
    local parts = {}
    for i = 1, ACTION_BAR_UTILITY_BAR_SIZE do
        local q = quick[i]
        parts[i] = q and (tostring(q.t) .. ":" .. tostring(q.id or 0)) or "-"
    end
    return table.concat(parts, ",")
end

function A.QuickText(quick)
    if not quick then return GetString(SI_FURYSARMORY_QUICKSLOTS_NOT_SAVED_FURY_S_ARMORY) end
    local names = {}
    for i = 1, ACTION_BAR_UTILITY_BAR_SIZE do
        local q = quick[i]
        if q and q.t ~= ACTION_TYPE_NOTHING then names[#names + 1] = q.n or "?" end
    end
    return zo_strformat(GetString(SI_FURYSARMORY_QUICKSLOTS_3),
        tostring((#names > 0 and table.concat(names, ", ") or GetString(SI_FURYSARMORY_ALL_EMPTY))))
end

-- The bag slot of an item to put in a quickslot: the exact saved one (same link) first, then any
-- of the same kind.
local function FindItem(q)
    local same
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemId(BAG_BACKPACK, slot) == q.id then
            if q.link and GetItemLink(BAG_BACKPACK, slot) == q.link then return slot end
            same = same or slot
        end
    end
    return same
end

local ANSWER_MS = 1000   -- the server has answered the last one by then
local job                -- the one under way; a newer load takes its place
-- Puts saved quickslots back (after a variation loaded). name = the variation, for the chat line.
function A.QuickPut(quick, name)
    if job then job.stopped = true end
    job = nil
    if not quick or not A.QuickOn() then return end
    local todo = {}
    for i = 1, ACTION_BAR_UTILITY_BAR_SIZE do
        local q = quick[i]
        if q and not SlotMatches(i, q) then todo[#todo + 1] = i end
    end
    if #todo == 0 then return end
    local asked, missing = {}, {}
    local mine
    local function Report()
        if job ~= mine then return end
        job = nil
        -- counted once the game has done them, not when it was asked
        local done = 0
        for _, i in ipairs(asked) do
            if SlotMatches(i, quick[i]) then done = done + 1 end
        end
        local text = zo_strformat(GetString(SI_FURYSARMORY_QUICKSLOTS_FOR_SET), name or GetString(SI_FURYSARMORY_THIS_VARIATION), done == 1
            and (GetString(SI_FURYSARMORY_N1_SLOT)) or (zo_strformat(GetString(SI_FURYSARMORY_SLOTS_4), tostring(done))))
        if #missing > 0 then
            text = zo_strformat(GetString(SI_FURYSARMORY_NOT_IN_YOUR_BAG_4), tostring(text), table.concat(missing, ", "))
        end
        A.Msg(text)
    end
    mine = A.Theme.Paced(todo, function(i)
        local q = quick[i]
        if IsUnitInCombat("player") or SlotMatches(i, q) then return end
        if q.t == ACTION_TYPE_NOTHING then
            CallSecureProtected("ClearSlot", i, CAT)
            asked[#asked + 1] = i
        elseif q.t == ACTION_TYPE_ITEM then
            local slot = FindItem(q)
            if slot then
                CallSecureProtected("SelectSlotItem", BAG_BACKPACK, slot, i, CAT)
                asked[#asked + 1] = i
            else
                missing[#missing + 1] = q.n or "?"
            end
        else
            CallSecureProtected("SelectSlotSimpleAction", q.t, q.id, i, CAT)
            asked[#asked + 1] = i
        end
    end, GAP_MS, function() zo_callLater(Report, ANSWER_MS) end)
    job = mine
end
