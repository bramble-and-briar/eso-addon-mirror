-- Fury's Quality of Life - Stickerbook bind.
-- Idea from AutoBind by ShinyBones (credited in the README and on the ESOUI page). Our own
-- code.
-- A set piece goes into your Set Collection when it becomes bound to you.

local QOL = FurysQualityOfLife

local EVENT_NAME = QOL.name .. "Bind"
local STEP = QOL.name .. "BindStep"
local GAP_MS = 500        -- pause between two binds, and before checking that a bind took
local WAIT_MS = 500       -- check again this often while a loot window is open
local TRIES = 3           -- binds of the same piece before giving up

-- A piece that lands in the bag while a loot window is still open can be refused by the game without a
-- word.

local queue = {}   -- pieces to bind: { slot, id }
local mailOpen = false
local bound = 0
local last   -- { slot, id, tries } of the bind we are waiting on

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

local function UniqueId(slot)
    local id = GetItemUniqueId(BAG_BACKPACK, slot)   -- nil for an empty slot
    return id and Id64ToString(id)
end

-- Still the same piece in that slot, and still one to bind. Bags move while a bind or a question waits.
local function StillWanted(piece)
    return UniqueId(piece.slot) == piece.id and Wanted(BAG_BACKPACK, piece.slot) ~= nil
end

-- The pieces in the bag to bind: one per item id, the lowest quality.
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
    local pieces = {}
    for _, found in pairs(best) do pieces[#pieces + 1] = { slot = found.slot, id = UniqueId(found.slot) } end
    table.sort(pieces, function(a, b) return a.slot < b.slot end)
    return pieces
end

-- True while binds you asked for (button, key, /fqol bind) are in the queue; their lines always show.
-- Binds the addon starts itself (when looted, at a vendor) follow the chat levels: "Bound" is
-- informational, "Couldn't bind" important.
local byHand = false

-- A whole sentence for one piece or for several (translators see the full line).
local function Pieces(n, oneId, manyId)
    if n == 1 then return GetString(oneId) end
    return zo_strformat(GetString(manyId), tostring(n))
end

local function NextBind()
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    -- Wait only while a loot window is open. Waiting for every interaction to end never finishes:
    -- the game still reports one long after the merchant closed.
    if IsLooting() then
        EVENT_MANAGER:RegisterForUpdate(STEP, WAIT_MS, NextBind)   -- the game may refuse binds now
        return
    end
    if last then
        if IsItemBound(BAG_BACKPACK, last.slot) then
            bound = bound + 1
        elseif last.tries < TRIES and StillWanted(last) then
            last.tries = last.tries + 1
            BindItem(BAG_BACKPACK, last.slot)
            EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
            return
        elseif StillWanted(last) then
            QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_COULDN_T_BIND_FOR_YOUR_SET), GetItemLink(BAG_BACKPACK, last.slot)),
                "bind", not byHand and "imp" or nil)
        end
        last = nil
    end
    local piece = table.remove(queue, 1)
    while piece and not StillWanted(piece) do piece = table.remove(queue, 1) end
    if not piece then
        if bound > 0 then
            QOL.Msg(Pieces(bound, SI_FURYSQUALITYOFLIFE_BOUND_1_SET_PIECE_IN_YOUR_SET_COLLECTION,
                    SI_FURYSQUALITYOFLIFE_BOUND_N_SET_PIECES_IN_YOUR_SET_COLLECTION),
                "bind", not byHand and "minor" or nil)
        end
        bound = 0
        byHand = false
        return
    end
    BindItem(BAG_BACKPACK, piece.slot)
    last = { slot = piece.slot, id = piece.id, tries = 1 }
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

local function BindPieces(pieces, hand)
    if hand then byHand = true end
    for _, piece in ipairs(pieces) do queue[#queue + 1] = piece end
    EVENT_MANAGER:UnregisterForUpdate(STEP)
    EVENT_MANAGER:RegisterForUpdate(STEP, GAP_MS, NextBind)
end

-- The button, the key and /qol bind.
function QOL.BindForCollection()
    local pieces = Find()
    if #pieces == 0 then
        local quality = QOL.SV().bindQuality
        if quality < ITEM_FUNCTIONAL_QUALITY_LEGENDARY then
            QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_NO_SET_PIECES_IN_YOUR_BAG_OR_BETTER_THAN), QOL.QUALITY_NAMES[quality]))
        else
            QOL.Msg(GetString(SI_FURYSQUALITYOFLIFE_NO_SET_PIECES_IN_YOUR_BAG_TO_BIND))
        end
        return
    end
    local n = #pieces
    QOL.Theme.Confirm(QOL.title,
        Pieces(n, SI_FURYSQUALITYOFLIFE_BIND_1_SET_PIECE_FOR_YOUR_SET_COLLECTION,
            SI_FURYSQUALITYOFLIFE_BIND_N_SET_PIECES_FOR_YOUR_SET_COLLECTION),
        GetString(SI_FURYSQUALITYOFLIFE_BIND_2), function() BindPieces(pieces, true) end)
end

-- After Open all: with Bind when looted on, one more look through the bag, so a piece the loot event
-- missed is still bound. No pop-up, like Bind when looted itself.
function QOL.BindAfterOpenAll()
    if not QOL.SV().bindOnLoot then return end
    local pieces = Find()
    if #pieces > 0 then BindPieces(pieces) end
end

-- Bind when looted: a new item in the bag.
local function OnSlotUpdate(_, bag, slot)   -- only new items arrive (REGISTER_FILTER_IS_NEW_ITEM)
    -- A piece taken from a mail or a trade is not loot. Bound, it can never be sold or handed on, so
    -- those are left alone (Bind when a vendor opens and the Bind button still see them later).
    if mailOpen or SCENE_MANAGER:IsShowing("mailInbox") or TRADE_WINDOW:IsTrading() then return end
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
    BindPieces({ { slot = pick, id = UniqueId(pick) } })
end

-- The mailbox is watched by its events: the gamepad's mail screen is another scene than the keyboard's.
local function OnMailOpened() mailOpen = true end
local function OnMailClosed() mailOpen = false end

-- Bind when a vendor opens: one look through the bag as the merchant opens; the pieces bind while the
-- window is open.
local function OnOpenStore()
    local pieces = Find()
    if #pieces > 0 then BindPieces(pieces) end
end

-- /qol binddebug: the switches, and every set piece in the bag with the reason it would or wouldn't be
-- bound.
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
    if GetItemFunctionalQuality(bag, slot) > QOL.SV().bindQuality then
        return "better than your best quality to bind"
    end
    if IsItemSetCollectionPieceUnlocked(GetItemLinkItemId(GetItemLink(bag, slot))) then
        return "already in your Set Collection"
    end
    return "WOULD BIND"
end

function QOL.BindDebug()
    local sv = QOL.SV()
    QOL.Msg("Bind when looted " .. (sv.bindOnLoot and "on" or "off") .. ", Bind when a vendor opens " .. (sv.bindAtVendor and "on" or "off")
        ..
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
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_MAIL_OPEN_MAILBOX)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_MAIL_CLOSE_MAILBOX)
    mailOpen = false
    if QOL.SV().bindAtVendor then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_OPEN_STORE, OnOpenStore)
    end
    vendorWatch = QOL.SV().bindAtVendor == true
    if QOL.SV().bindOnLoot then
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_OPEN_MAILBOX, OnMailOpened)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_MAIL_CLOSE_MAILBOX, OnMailClosed)
        EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnSlotUpdate)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON,
            INVENTORY_UPDATE_REASON_DEFAULT)
        EVENT_MANAGER:AddFilterForEvent(EVENT_NAME, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_IS_NEW_ITEM, true)
    end
end

function QOL.InitBind()
    QOL.RefreshBind()
end
