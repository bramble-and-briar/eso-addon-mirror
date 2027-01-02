-- Fury's Quality of Life: the holiday charity writs in the bag, destroyed in one go.
local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "EventWrits"

-- Destroy event writs: one press destroys every holiday charity writ in your bag (Deep Winter,
-- Imperial, New Life, Witches Festival).
local EVENT_WRIT_IDS = {
    [145531] = true, [145545] = true, [145569] = true, [145570] = true, [145572] = true, [145574] = true,   -- New Life
    [153482] = true, [153510] = true, [153748] = true, [153749] = true,                                    -- Witches Festival
    [156731] = true, [156732] = true, [156733] = true, [156735] = true, [156736] = true,                   -- Deep Winter
    [167169] = true, [167170] = true, [167171] = true, [167172] = true,                                    -- Imperial
}
local DESTROY_NAME = EVENT_NAME .. "DestroyWrits"
local DESTROY_STEP_MS = 150
local destroying   -- { had, tried }

local function IsEventWrit(slot)
    if IsItemPlayerLocked(BAG_BACKPACK, slot) then return false end
    if EVENT_WRIT_IDS[GetItemId(BAG_BACKPACK, slot)] then return true end
    if GetItemType(BAG_BACKPACK, slot) ~= ITEMTYPE_MASTER_WRIT then return false end
    return zo_strlower(GetItemName(BAG_BACKPACK, slot)):find("charity writ", 1, true) ~= nil
end

function QOL.CountEventWrits()
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsEventWrit(slot) then n = n + GetSlotStackSize(BAG_BACKPACK, slot) end
    end
    return n
end

-- A whole sentence for one writ or for several.
local function WritText(n, oneId, manyId)
    if n == 1 then return GetString(oneId) end
    return zo_strformat(GetString(manyId), tostring(n))
end

local function DestroyDone()
    local had = destroying.had
    destroying = nil
    -- a moment for the server to answer, then say what went and anything that stayed
    zo_callLater(function()
        local left = QOL.CountEventWrits()
        local text = WritText(zo_max(had - left, 0), SI_FURYSQUALITYOFLIFE_DESTROYED_1_EVENT_WRIT,
            SI_FURYSQUALITYOFLIFE_DESTROYED_N_EVENT_WRITS)
        if left > 0 then
            text = text .. " "
                .. WritText(left, SI_FURYSQUALITYOFLIFE_STILL_IN_YOUR_BAG_1_EVENT_WRIT,
                    SI_FURYSQUALITYOFLIFE_STILL_IN_YOUR_BAG_N_EVENT_WRITS)
        end
        QOL.Msg(text)
        QOL.RefreshOpenAllButtons()
    end, 1000)
end

-- After the pop-up only the writs it listed go: one that arrived since then stays.
local function Listed(slot)
    local only = destroying.only
    return not only or only[slot] == Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))
end

local function DestroyStep()
    if not destroying then return end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if not destroying.tried[slot] and IsEventWrit(slot) and Listed(slot) then
            destroying.tried[slot] = true
            DestroyItem(BAG_BACKPACK, slot)
            return
        end
    end
    EVENT_MANAGER:UnregisterForUpdate(DESTROY_NAME)
    DestroyDone()
end

function QOL.DestroyEventWrits(only)
    if destroying then return end
    local had = QOL.CountEventWrits()
    if had == 0 then
        QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_EVENT_WRITS_IN_YOUR_BAG))
        return
    end
    destroying = { had = had, tried = {}, only = only }
    EVENT_MANAGER:RegisterForUpdate(DESTROY_NAME, DESTROY_STEP_MS, DestroyStep)
    DestroyStep()
end

-- The pop-up's list: each writ's name once with how many, and which bag slots hold them.
local WRIT_LINES = 12
local function WritList()
    local counts, names, only = {}, {}, {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if IsEventWrit(slot) then
            local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemName(BAG_BACKPACK, slot))
            if not counts[name] then names[#names + 1] = name end
            counts[name] = (counts[name] or 0) + GetSlotStackSize(BAG_BACKPACK, slot)
            only[slot] = Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))
        end
    end
    table.sort(names)
    local lines = {}
    for i = 1, zo_min(#names, WRIT_LINES) do
        lines[i] = counts[names[i]] > 1 and (names[i] .. " x" .. counts[names[i]]) or names[i]
    end
    if #names > WRIT_LINES then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_DESTROY_WRITS_MORE), tostring(#names - WRIT_LINES))
    end
    return table.concat(lines, "\n"), only
end

-- The key bar entry and the key list the writs and ask first; only the listed ones go.
function QOL.AskDestroyEventWrits()
    if QOL.CountEventWrits() == 0 then
        QOL.DestroyEventWrits()
        return
    end
    local list, only = WritList()
    QOL.Theme.Confirm(GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2),
        GetString(SI_FURYSQUALITYOFLIFE_DESTROY_WRITS_ASK) .. "\n\n" .. list,
        GetString(SI_FURYSQUALITYOFLIFE_DESTROY_EVENT_WRITS_2), function() QOL.DestroyEventWrits(only) end, nil, "danger")
end
