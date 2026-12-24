-- Fury's Quality of Life - Stickerbook bind
-- Idea from AutoBind by ShinyBones (credited in the README and on the ESOUI page). Our own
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
local GAP_MS = 500        -- pause between two binds, and before checking that a bind took
local WAIT_MS = 500       -- check again this often while a loot window is open
local TRIES = 3           -- binds of the same piece before giving up

-- 2026.12.08.05 (Albert: a staff from a box didn't bind on one character): a piece that lands in
-- the bag while a loot window is still open can be refused by the game without a word. Binding
-- now waits until the loot window is closed, checks that each bind took,
-- and tries again (up to 3 times) when it didn't.

local queue = {}
local bound = 0
local last   -- { slot, tries } of the bind we are waiting on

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

-- 2026.12.13.19: true while binds you asked for (button, key, /fqol bind) are in the queue; their
-- lines always show. Binds the addon starts itself (when looted, at a vendor) follow the chat
-- levels: "Bound" is informational, "Couldn't bind" important.
local byHand = false

-- A whole sentence for one piece or for several (translators see the full line).
local function Pieces(n, oneId, manyId)
    if n == 1 then return GetString(oneId) end
    return zo_strformat(GetString(manyId), tostring(n))
end

local function NextBind()
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    -- 2026.12.08.09: wait only while a loot window is open. Waiting for every interaction to end
    -- never finished for Albert (the game still reported one long after the merchant closed).
    if IsLooting() then
        EVENT_MANAGER:RegisterForUpdate(STEP, WAIT_MS, NextBind)   -- the game may refuse binds now
        return
    end
    if last then
        if IsItemBound(BAG_BACKPACK, last.slot) then
            bound = bound + 1
        elseif last.tries < TRIES and Wanted(BAG_BACKPACK, last.slot) then
            last.tries = last.tries + 1
            BindItem(BAG_BACKPACK, last.slot)
            EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
            return
        elseif Wanted(BAG_BACKPACK, last.slot) then
            QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_COULDN_T_BIND_FOR_YOUR_SET), GetItemLink(BAG_BACKPACK, last.slot)),
                "bind", not byHand and "imp" or nil)
        end
        last = nil
    end
    local slot = table.remove(queue, 1)
    while slot and not Wanted(BAG_BACKPACK, slot) do slot = table.remove(queue, 1) end
    if not slot then
        if bound > 0 then
            QOL.Msg(Pieces(bound, SI_FURYSQUALITYOFLIFE_BOUND_1_SET_PIECE_IN_YOUR_SET_COLLECTION, SI_FURYSQUALITYOFLIFE_BOUND_N_SET_PIECES_IN_YOUR_SET_COLLECTION), "bind", not byHand and "minor" or nil)
        end
        bound = 0
        byHand = false
        return
    end
    BindItem(BAG_BACKPACK, slot)
    last = { slot = slot, tries = 1 }
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

local function BindSlots(slots, hand)
    if hand then byHand = true end
    for _, slot in ipairs(slots) do queue[#queue + 1] = slot end
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

-- The button, the key and /qol bind.
function QOL.BindForCollection()
    local slots = Find()
    if #slots == 0 then
        local quality = QOL.SV().bindQuality
        if quality < ITEM_FUNCTIONAL_QUALITY_LEGENDARY then
            QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NO_SET_PIECES_IN_YOUR_BAG_OR_BETTER_THAN), QOL.QUALITY_NAMES[quality]))
        else
            QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_SET_PIECES_IN_YOUR_BAG_TO_BIND))
        end
        return
    end
    local n = #slots
    QOL.Theme.Confirm(QOL.title,
        Pieces(n, SI_FURYSQUALITYOFLIFE_BIND_1_SET_PIECE_FOR_YOUR_SET_COLLECTION, SI_FURYSQUALITYOFLIFE_BIND_N_SET_PIECES_FOR_YOUR_SET_COLLECTION),
        GetString(SI_FURYSQUALITYOFLIFE_BIND_2), function() BindSlots(Find(), true) end)
end

-- After Open all (2026.12.08.05): with Bind when looted on, one more look through the bag, so a
-- piece the loot event missed is still bound. No pop-up, like Bind when looted itself.
function QOL.BindAfterOpenAll()
    if not QOL.SV().bindOnLoot then return end
    local slots = Find()
    if #slots > 0 then BindSlots(slots) end
end

-- Bind when looted: a new item in the bag.
local function OnSlotUpdate(_, bag, slot)   -- only new items arrive (REGISTER_FILTER_IS_NEW_ITEM, 2026.12.17.07)
    -- 2026.12.23.06 (full review A6): a piece taken from a mail or a trade is not loot. Bound, it
    -- can never be sold or handed on, so those are left alone (Bind when a vendor opens and the
    -- Bind button still see them later).
    if SCENE_MANAGER:IsShowing("mailInbox") or TRADE_WINDOW:IsTrading() then return end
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

-- Bind when a vendor opens (2026.12.08.06, Albert's ask): one look through the bag as the
-- merchant opens; the pieces bind while the window is open (2026.12.08.10, Albert's ask).
local function OnOpenStore()
    local slots = Find()
    if #slots > 0 then BindSlots(slots) end
end

-- /qol binddebug (2026.12.08.08, Albert: the vendor check didn't bind): the switches, and every
-- set piece in the bag with the reason it would or wouldn't be bound.
local vendorWatch = false

local function Why(bag, slot)
    if IsItemBoPAndTradeable(bag, slot) then
        if not QOL.SV().bindTradeable then return "group loot you could still trade" end
    elseif GetItemBindType(bag, slot) ~= BIND_TYPE_ON_EQUIP then
        return "doesn't bind on equip (bind type " .. GetItemBindType(bag, slot) .. ")"
    end
    if IsItemBound(bag, slot) then return "already bound" end
    if IsItemPlayerLocked(bag, slot) then return "locked" end
    if IsItemStolen(bag, slot) then return "stolen" end
    if GetItemFunctionalQuality(bag, slot) > QOL.SV().bindQuality then return "better than your best quality to bind" end
    if IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(GetItemLink(bag, slot))) then return "already in your Set Collection" end
    return "WOULD BIND"
end

function QOL.BindDebug()
    local sv = QOL.SV()
    QOL.Msg("Bind when looted " .. (sv.bindOnLoot and "on" or "off") .. ", Bind when a vendor opens " .. (sv.bindAtVendor and "on" or "off") ..
        " (listening: " .. (vendorWatch and "yes" or "no") .. "), group loot " .. (sv.bindTradeable and "on" or "off") ..
        ", waiting binds " .. #queue .. ", interaction " .. GetInteractionType() .. ".")
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local link = GetItemLink(BAG_BACKPACK, slot)
        if link ~= "" and IsItemLinkSetCollectionPiece(link) then
            n = n + 1
            QOL.Msg(link .. ": " .. Why(BAG_BACKPACK, slot))
        end
    end
    if n == 0 then QOL.Msg("No set pieces in your bag.") end
end

function QOL.RefreshBind()
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_OPEN_STORE)
    if QOL.SV().bindAtVendor then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_STORE, OnOpenStore)
    end
    vendorWatch = QOL.SV().bindAtVendor == true
    if QOL.SV().bindOnLoot then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true)
    end
end

function QOL.InitBind()
    QOL.RefreshBind()
end
