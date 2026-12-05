-- Fury's Quality of Life - bind for the Set Collection
-- Idea from AutoBind by ShinyBones (credited in the settings, README and ESOUI page). Our own
-- code.
--
-- A set piece goes into your Set Collection when it becomes bound to you. Gear that binds on
-- equip only unlocks once you bind it, so this finds those pieces in your bag and binds them,
-- after one pop-up: "Bind 4 set pieces for your Set Collection?". Bound items can't be traded
-- or sold to other players any more, which is why it asks first.
-- Only pieces you don't have in your collection yet, not locked, not stolen, and not already
-- bound; items you looted in a group that can still be traded are left alone, so a group mate
-- can still ask for them. Of the same piece only one is bound, the lowest quality. Nothing
-- better than the "Best quality to bind" setting is touched (starts at Epic).
-- With "Bind when looted" on, new pieces are bound as they land in your bag, without asking.
-- 1.0.34 (Albert: "I looted an item I don't have in my sticker book and it didn't auto bind"):
-- dungeon drops bind on pickup but stay tradeable with the group for 2 hours, and the game only
-- adds them to the Set Collection once bound. "Also bind group loot you could still trade"
-- (starts off) binds those too. The game's own Bind action works on them the same way.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Bind"
local STEP = QOL.name .. "BindStep"
local GAP_MS = 150        -- pause between two binds

local queue = {}
local bound = 0

-- Can this item be bound for the collection? Returns its item id, or nil.
local function Wanted(bag, slot)
    if IsItemBoPAndTradeable(bag, slot) then
        if not QOL.SV().bindTradeable then return nil end
    elseif GetItemBindType(bag, slot) ~= BIND_TYPE_ON_EQUIP then
        return nil
    end
    if IsItemBound(bag, slot) then return nil end
    if IsItemPlayerLocked(bag, slot) or IsItemStolen(bag, slot) then return nil end
    if GetItemFunctionalQuality(bag, slot) > QOL.SV().bindQuality then return nil end
    local link = GetItemLink(bag, slot)
    if not IsItemLinkSetCollectionPiece(link) then return nil end
    local itemId = GetItemLinkItemId(link)
    if IsItemSetCollectionPieceUnlocked(itemId) then return nil end
    return itemId
end

-- The pieces in the bag to bind: one slot per item id, the lowest quality.
local function Find()
    local best = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local itemId = Wanted(BAG_BACKPACK, slot)
        if itemId then
            local quality = GetItemFunctionalQuality(BAG_BACKPACK, slot)
            local have = best[itemId]
            if not have or quality < have.quality then
                best[itemId] = { slot = slot, quality = quality }
            end
        end
    end
    local slots = {}
    for _, found in pairs(best) do slots[#slots + 1] = found.slot end
    table.sort(slots)
    return slots
end

local function Pieces(n)
    if n == 1 then return "1 set piece" end
    return n .. " set pieces"
end

local function NextBind()
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    local slot = table.remove(queue, 1)
    while slot and not Wanted(BAG_BACKPACK, slot) do slot = table.remove(queue, 1) end
    if not slot then
        if bound > 0 then QOL.Msg("Bound " .. Pieces(bound) .. ". They are in your Set Collection now.") end
        bound = 0
        return
    end
    BindItem(BAG_BACKPACK, slot)
    bound = bound + 1
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

local function BindSlots(slots)
    for _, slot in ipairs(slots) do queue[#queue + 1] = slot end
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

-- The button, the key and /qol bind.
function QOL.BindForCollection()
    local slots = Find()
    if #slots == 0 then
        local quality = QOL.SV().bindQuality
        local better = quality < ITEM_FUNCTIONAL_QUALITY_LEGENDARY and (", or better than " .. QOL.QUALITY_NAMES[quality]) or ""
        QOL.Msg("No set pieces in your bag to bind: they are in your Set Collection already, bound, locked or stolen" .. better .. ".")
        return
    end
    local n = #slots
    QOL.Theme.Confirm(QOL.title,
        "Bind " .. Pieces(n) .. " for your Set Collection?\n\nBound items can't be traded or sold to other players any more.",
        "Bind", function() BindSlots(Find()) end)
end

-- Bind when looted: a new item in the bag.
local function OnSlotUpdate(_, bag, slot, isNewItem)
    if not isNewItem then return end
    local itemId = Wanted(bag, slot)
    if not itemId then return end
    -- the same piece may already be in the bag: bind the lowest quality one
    local pick, pickQuality = slot, GetItemFunctionalQuality(bag, slot)
    for other = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if other ~= slot and Wanted(BAG_BACKPACK, other) == itemId then
            local quality = GetItemFunctionalQuality(BAG_BACKPACK, other)
            if quality < pickQuality then pick, pickQuality = other, quality end
        end
    end
    BindSlots({ pick })
end

function QOL.RefreshBind()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    if QOL.SV().bindOnLoot then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    end
end

function QOL.InitBind()
    QOL.RefreshBind()
end
