-- Fury's Armory Toolset: saved gear locks and marks (2026.12.15.55, Albert: "I want an autolock on
-- anything I put in a set and an icon on the item like the in game armory does").
--   Lock: every piece saved in one of this character's gear sets or variations gets the game's
--   own lock, so it can't be sold, taken apart or traded by mistake. Fury's Armory Toolset never takes a
--   lock off again: that stays your call (right-click the item, Unlock).
--   Mark: the same pieces show the armory icon in your bag and bank lists, in Fury violet so it
--   can be told from the game's own armory mark.
--   Both are off until you turn them on.
local A = FurysArmory

-- 2026.12.19: the mark follows the theme accent (Fury violet A08CFF, or the game's selected-text color)
local saved, savedSigs, savedAt = {}, {}, -10

-- { [item id] = true } for every piece in this character's gear sets and variations. Read again
-- after two seconds, so a save or a delete shows without anything having to tell it.
local function Saved()
    local now = GetFrameTimeSeconds()
    if now - savedAt < 2 then return saved end
    savedAt = now
    saved = {}
    local c = A.Char()
    for _, var in pairs(c.vars or {}) do
        for _, g in ipairs(var.snap and var.snap.gear or {}) do
            if g.u then saved[g.u] = true end
        end
    end
    -- 2026.12.18.18: gear sets are one list for all characters, so their pieces count by copy
    -- (the same item, trait, quality and enchant) as well as by the piece that was saved
    savedSigs = {}
    for _, set in pairs(A.Sets()) do
        for _, g in ipairs(set.gear or {}) do
            if g.u then saved[g.u] = true end
            if g.link then savedSigs[A.ItemSig(g.link)] = true end
        end
    end
    return saved
end

local function IsSaved(bag, slot)
    local uid = GetItemUniqueId(bag, slot)
    if not uid then return false end
    if Saved()[Id64ToString(uid)] then return true end
    local link = GetItemLink(bag, slot)
    return link ~= "" and savedSigs[A.ItemSig(link)] == true
end

function A.LockOn() return A.IsOn() and A.SV().lockSaved == true end
function A.MarkOn() return A.IsOn() and A.SV().markSaved == true end

-- Locks the saved pieces that are on you, in your bag or in your bank and not locked yet.
-- quiet = true: no chat line when there was nothing to lock.
local locking = false
function A.LockSaved(quiet)
    if not A.LockOn() or locking then return end
    savedAt = -10
    local mine = Saved()
    local bags = { BAG_WORN, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
    for _, bag in ipairs(A.OpenBags()) do
        if IsHouseBankBag(bag) then bags[#bags + 1] = bag end
    end
    local todo = {}
    for _, bag in ipairs(bags) do
        for slot = 0, GetBagSize(bag) - 1 do
            local uid = GetItemUniqueId(bag, slot)
            if uid and (mine[Id64ToString(uid)] or IsSaved(bag, slot)) and not IsItemPlayerLocked(bag, slot) and CanItemBePlayerLocked(bag, slot) then
                todo[#todo + 1] = { bag = bag, slot = slot, u = Id64ToString(uid) }
            end
        end
    end
    if #todo == 0 then
        if not quiet then A.Msg(GetString(SI_FURYSARMORY_EVERY_SAVED_PIECE_ON_YOU_IN)) end
        return
    end
    locking = true
    A.Theme.Paced(todo, function(t)
        -- looked at again: the piece may have moved while the others were locked
        local uid = GetItemUniqueId(t.bag, t.slot)
        if uid and Id64ToString(uid) == t.u then SetItemIsPlayerLocked(t.bag, t.slot, true) end
    end, 120, function()
        locking = false
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_LOCKED_SAVED_IN_YOUR_GEAR_SETS), #todo == 1 and (GetString(SI_FURYSARMORY_N1_PIECE)) or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(#todo)))))
    end)
end

-- The mark in the game's own item lists (bag, bank, storage chests).
-- 2026.12.15.57 (Albert: "I am not seeing armory icon on the saved sets"): .55 added the icon to
-- the row's status icon. That one only starts drawing when it comes out of hiding, so on a row
-- that already showed an icon there (the lock) ours was never drawn; and other marks can sit on
-- that spot. Now the mark is a small texture of its own on the corner of the item's picture.
local hooked = false
local function AddMark(row, slotData)
    local mark = row.furysArmoryMark
    local show = false
    if A.MarkOn() and slotData and slotData.bagId and slotData.slotIndex
       and slotData.equipType ~= nil and slotData.equipType ~= EQUIP_TYPE_INVALID then
        show = IsSaved(slotData.bagId, slotData.slotIndex)
    end
    if not show then
        if mark then mark:SetHidden(true) end
        return
    end
    if not mark then
        local button = row:GetNamedChild("Button")
        if not button then return end
        mark = WINDOW_MANAGER:CreateControl(row:GetName() .. "FurysArmoryMark", row, CT_TEXTURE)
        mark:SetTexture(ZO_IN_ARMORY_BUILD_ICON)
        mark:SetColor(A.Theme.VIOLET:UnpackRGBA())
        mark:SetDimensions(22, 22)
        mark:SetAnchor(BOTTOMLEFT, button, BOTTOMLEFT, -8, 6)
        mark:SetDrawLayer(DL_OVERLAY)
        row.furysArmoryMark = mark
    end
    mark:SetHidden(false)
end

-- The rows on screen are drawn again, so a mark shows or goes without scrolling first.
function A.RefreshMarks()
    if not hooked then return end
    savedAt = -10
    ZO_ScrollList_RefreshVisible(ZO_PlayerInventoryList)
    ZO_ScrollList_RefreshVisible(ZO_PlayerBankBackpack)
    ZO_ScrollList_RefreshVisible(ZO_HouseBankBackpack)
end

function A.MarksListen()
    if hooked or not A.MarkOn() then return end
    hooked = true
    SecurePostHook(_G, "ZO_UpdateStatusControlIcons", AddMark)
    A.RefreshMarks()
end
