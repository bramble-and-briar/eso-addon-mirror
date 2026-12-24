-- Fury's Armory Toolset: gear storage (2026.12.15.35, Albert: "let's get started on the bank swap
-- feature ... I will be keeping multiple duplicate sets in the bank").
--   Off until you turn it on (Fury's Armory Toolset settings > Gear storage).
--   A load at your open bank or a house storage chest takes the variation's gear out, puts it on,
--   and puts back the gear of the variation you just left. Away from the bank, gear in your bag
--   goes on, and the next time you open the bank or the chest a pop-up asks to finish the rest.
--   Duplicate sets: a piece is found by its own id first (the exact copy that was saved), then any
--   copy with the same item, trait, quality, enchant and level. Each copy is used once, so two identical
--   rings take two copies. A copy another character took out is simply not there to be counted.
--   Items move with the game's own RequestMoveItem (a protected call, so through
--   CallSecureProtected), which the game only allows while that bank or chest is open.
local A = FurysArmory
local EVENTS = A.name .. "Storage"
local G = LibFury.Gear
local MOVE_MS = 200   -- for the wait estimate only: each move waits for the game's answer
-- 2026.12.23.03 (full review E3, Albert: "J1"): the bank and chest code lives once, in LibFury
-- (LibFury.Gear): telling copies apart, the open bank bags, what each storage chest held, where
-- each piece is, the moves, the banker. This file used to carry its own copy of all of it, with
-- its own chest memory in this addon's saved data; that copy was moved into LibFury's on
-- 2026.12.22.03 (G.SeedChests in BankSide.lua) and LibFury has kept it up since. The names below
-- stay, so the rest of the addon reads as before.
local function Clean(text) return zo_strformat("<<1>>", text or "") end

function A.Storage()
    local sv = A.SV()
    if not sv.storage then sv.storage = { on = false, putBack = true, keepShared = false } end
    return sv.storage
end

function A.StorageOn() return A.IsOn() and A.Storage().on == true end

A.ItemNear, A.ItemSig = G.ItemNear, G.ItemSig
A.OpenBags, A.RememberOpenChest = G.OpenBags, G.RememberOpenChest
A.BagSlot, A.DepositSlot, A.RunMoves = G.BagSlot, G.DepositSlot, G.RunMoves
A.BankerOwned = G.BankerOwned

------------------------------------------------------------------------------
-- Where each piece of a variation comes from
------------------------------------------------------------------------------
-- Everything in your bag and, with Gear storage on, in your bank and the chests you opened
-- (see G.OwnedItems for the fields).
function A.OwnedItems() return G.OwnedItems(A.StorageOn()) end

local AWAY = { bank = true, chest = true }   -- waits for the bank or the chest

-- One entry per saved piece: { g = the piece, src, item, near } (see G.GearPlan). The second
-- result is every copy that was looked at (for the side panel's copy counts).
-- items (optional): what A.OwnedItems() gave, so several plans in a row read the bags only once.
function A.GearPlan(target, items)
    return G.GearPlan(target, items or A.OwnedItems())
end

-- The side panel's tag per piece, by equip slot: Worn, Bag, Bank (with the number of copies), the
-- chest's name, or Not found.
function A.GearWhere(target)
    local where = {}
    local plan, pool = A.GearPlan(target)
    for _, p in ipairs(plan) do
        local text
        if p.src == "worn" then
            text = GetString(SI_FURYSARMORY_WORN)
        elseif p.src == "later" then
            text = GetString(SI_FURYSARMORY_WORN_OTHER_SLOT)
        elseif p.src == "bag" then
            text = GetString(SI_FURYSARMORY_BAG)
        elseif p.src == "missing" then
            text = GetString(SI_FURYSARMORY_NOT_FOUND)
        else
            local copies, sig = 0, A.ItemSig(p.item.link)
            for _, it in ipairs(pool) do
                if it.where == p.item.where and AWAY[it.kind] == AWAY[p.item.kind] and A.ItemSig(it.link) == sig then copies = copies + 1 end
            end
            text = "|c" .. A.Theme.HEX.WARN .. p.item.where .. (copies > 1 and (zo_strformat(GetString(SI_FURYSARMORY_COPIES_2), tostring(copies))) or "") .. "|r"
        end
        if p.near then text = zo_strformat(GetString(SI_FURYSARMORY_NEAR_MATCH_2), tostring(text)) end
        where[p.g.e] = text
    end
    -- 2026.12.21.41 (one-product review, C1): with Fury's Inventory Ledger installed, a missing piece
    -- says where the Ledger last saw a copy (another character, a storage chest, a house).
    local ledger = rawget(_G, "FurysInventoryLedger")
    if ledger and ledger.WhereIds then
        local ids, any = {}, false
        for _, p in ipairs(plan) do
            local id = p.src == "missing" and GetItemLinkItemId(p.g.link)
            if id and id > 0 then ids[id], any = true, true end
        end
        if any then
            local places = ledger.WhereIds(ids)
            for _, p in ipairs(plan) do
                local at = p.src == "missing" and places[GetItemLinkItemId(p.g.link)]
                if at then
                    where[p.g.e] = "|c" .. A.Theme.HEX.WARN .. zo_strformat(GetString(SI_FURYSARMORY_ELSEWHERE), at) .. "|r"
                end
            end
        end
    end
    return where
end

------------------------------------------------------------------------------
-- Putting back
------------------------------------------------------------------------------
-- The pieces you wear that belong to the variation you are leaving: { [item id] = link }. Only
-- these can ever go back into the bank.
-- 2026.12.16.15 (Albert: "keep some in the bag for fast swaps and some in the bank"): each
-- variation says where its gear stays when you load another one: the bank (put back, the
-- default) or your bag. Own variations keep it on the variation (var.keep = "bag"); shared
-- builds per character (c.keepBag[id]), since each character keeps its own copies.
-- 2026.12.18.15 (Albert: "Everything defaults to bag unless the user choses bank"): new variations
-- are saved with keep = "bag"; a shared build made from now on carries bag = true, the default for
-- every character that hasn't picked (c.keepBag[id] = true or false). Older ones keep their setting.
function A.KeepBag(id)
    if id == nil then return false end
    if A.IsSharedId(id) then
        local pick = (A.Char().keepBag or {})[id]
        if pick ~= nil then return pick end
        local var = A.Var(id)
        return var ~= nil and var.bag == true
    end
    local var = A.Char().vars[id]
    return var ~= nil and var.keep == "bag"
end

function A.SetKeepBag(id, on)
    if A.IsSharedId(id) then
        local c = A.Char()
        c.keepBag = c.keepBag or {}
        local var = A.Var(id)
        local default = var ~= nil and var.bag == true
        if on == default then c.keepBag[id] = nil else c.keepBag[id] = on == true end
        if not next(c.keepBag) then c.keepBag = nil end
        return
    end
    local var = A.Char().vars[id]
    if var then var.keep = on and "bag" or nil end
end

-- Is the piece part of a variation that keeps its gear in the bag? (AO4: handy wins)
local function InBagVariation(u, link)
    local sig = A.ItemSig(link)
    local c = A.Char()
    local function Has(var)
        for _, g in ipairs((var and var.snap and A.VarSnap(var).gear) or {}) do
            if g.u == u or (g.link and A.ItemSig(g.link) == sig) then return true end
        end
        return false
    end
    for _, var in pairs(c.vars) do
        if var.keep == "bag" and Has(var) then return true end
    end
    for n in pairs(A.Shared().vars) do
        if A.KeepBag("s" .. n) and Has(A.Var("s" .. n)) then return true end
    end
    return false
end

function A.LeaveList(prevId, before)
    local out = {}
    if A.KeepBag(prevId) then return out end
    local var = prevId and A.Var(prevId)
    if not var then return out end
    local ids, copies = {}, {}
    for _, g in ipairs(A.VarSnap(var).gear or {}) do
        ids[g.u] = true
        copies[A.ItemSig(g.link)] = true
    end
    for _, b in ipairs(before.gear or {}) do
        if ids[b.u] or copies[A.ItemSig(b.link)] then out[b.u] = b.link end
    end
    return out
end

local function UsedByOther(u, link, id)
    local sig = A.ItemSig(link)
    for otherId, var in pairs(A.Char().vars) do
        if otherId ~= id then
            for _, g in ipairs(A.VarSnap(var).gear or {}) do
                if g.u == u or A.ItemSig(g.link) == sig then return true end
            end
        end
    end
    return false
end

-- The put-back pieces that are in your bag now (taken off), as moves. Pieces the variation you
-- are on uses stay, and with "keep gear other variations use" so do those. Pieces of a variation
-- set to keep its gear in the bag stay too (2026.12.16.15).
function A.BackMoves(back, target, id)
    local moves = {}
    if not back or not next(back) then return moves end
    local keepShared = A.Storage().keepShared
    local wanted = {}
    for _, g in ipairs(target.gear or {}) do wanted[g.u] = true end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local link = GetItemLink(BAG_BACKPACK, slot)
        if link ~= "" then
            local u = Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))
            if back[u] and not wanted[u] and not (keepShared and UsedByOther(u, link, id)) and not InBagVariation(u, link) then
                moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = u, name = Clean(GetItemLinkName(link)) }
            end
        end
    end
    return moves
end

-- 2026.12.18.07: how many pieces you took off wait in your bag to go back into the bank.
function A.BackWaiting()
    local p = A.Char().pending
    if not p or not p.back or not next(p.back) then return 0 end
    local n = 0
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local id = GetItemUniqueId(BAG_BACKPACK, slot)
        if id and p.back[Id64ToString(id)] then n = n + 1 end
    end
    return n
end

-- 2026.12.18.07: Skip on the checklist: the gear you took off stays in your bag.
function A.SkipBack()
    local p = A.Char().pending
    if not p then return end
    p.back = {}
    if not p.gear and A.GearPlan then
        local var = p.id and A.Var(p.id)
        local out = 0
        for _, g in ipairs(var and A.GearPlan(A.VarSnap(var)) or {}) do
            if g.src == "bank" or g.src == "chest" or g.src == "open" then out = out + 1 end
        end
        if out == 0 then A.Char().pending = nil end
    end
end

function A.MoveTime(count) return count * MOVE_MS + 1000 end

-- Is this piece part of a saved variation or gear set of this character? Only such pieces are
-- ever put back into the bank (2026.12.15.47: Wear used to send back whatever it replaced).
function A.InSaved(u, link)
    local sig = A.ItemSig(link)
    local c = A.Char()
    local function Holds(gear)
        for _, g in ipairs(gear or {}) do
            if g.u == u or (g.link and A.ItemSig(g.link) == sig) then return true end
        end
        return false
    end
    for _, var in pairs(c.vars or {}) do
        if Holds(A.VarSnap(var).gear) then return true end
    end
    for _, set in pairs(A.Sets()) do
        if Holds(set.gear) then return true end
    end
    return false
end

------------------------------------------------------------------------------
-- Your banker assistant
------------------------------------------------------------------------------
function A.SummonBanker()
    local id = A.BankerOwned()
    if id then A.CallAssistant(id) end
end

------------------------------------------------------------------------------
-- The bank or a chest was opened: finish the gear of the variation you are on
------------------------------------------------------------------------------
local function BankOpened()
    if not A.StorageOn() or A.IsLoading() or IsUnitInCombat("player") or not IsBankOpen() then return end
    local c = A.Char()
    local pending = c.pending
    if not pending then return end
    -- what waits: the gear of the variation you are on, or of a gear set you put on (2026.12.15.36)
    local target
    if pending.gear then
        target = { gear = pending.gear }
    else
        local var = pending.id and A.Var(pending.id)
        if not var or c.current ~= pending.id then return end
        target = A.VarSnap(var)
    end
    local out = 0
    for _, p in ipairs(A.GearPlan(target)) do
        if p.src == "open" then out = out + 1 end
    end
    local back = A.Storage().putBack and #A.BackMoves(pending.back, target, pending.id) or 0
    if out + back == 0 then return end
    -- 2026.12.15.47: asks first. This used to start by itself at every bank open, even days later.
    -- 2026.12.18.07: the checklist already asked you to open the bank: no second question
    if A.ChecklistWantsBank and A.ChecklistWantsBank() and not pending.gear then
        A.LoadGear(pending.id)
        return
    end
    local name = pending.name or A.Var(pending.id).name
    local function Count(n) return n == 1 and (GetString(SI_FURYSARMORY_N1_PIECE)) or (zo_strformat(GetString(SI_FURYSARMORY_PIECES_5), tostring(n))) end
    local parts = {}
    if out > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_OUT_OF_THE_BANK_AND_ON_3), tostring(Count(out))) end
    if back > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_YOU_TOOK_OFF_BACK_IN_2), tostring(Count(back))) end
    A.Theme.Confirm(zo_strformat(GetString(SI_FURYSARMORY_FINISH_2), tostring(name)), zo_strformat(GetString(SI_FURYSARMORY_STILL_HAS_GEAR_WAITING_DO_IT), name, table.concat(parts, ", ")),
        GetString(SI_FURYSARMORY_DO_IT), function()
            if A.Char().pending ~= pending or #A.OpenBags() == 0 then return end
            if pending.gear then
                A.WearGear(pending.gear, pending.name, pending.back)
            else
                A.LoadGear(pending.id)
            end
        end, function()
            if A.Char().pending == pending then A.Char().pending = nil end
        end)
end

local function OnOpenBank(_, bankBag)
    if bankBag ~= BAG_BANK and not IsHouseBankBag(bankBag) then return end
    -- a moment later, so the game has the bank's items ready
    zo_callLater(function()
        A.RememberOpenChest()   -- LibFury reads it too; this one makes sure it is read before the plan below
        BankOpened()
        A.RefreshChecklist(true)
        A.RefreshPicked()
        A.RefreshSets()
        A.ShowBankSide()
    end, 500)
end

-- Closing: LibFury reads the chest once more and hides the side window (its own bank events
-- run whenever this addon is on).
-- Only while Fury's Armory Toolset and Gear storage are both on. Off means off: no events.
function A.StorageListen()
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_OPEN_BANK)
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_CLOSE_BANK)
    if A.StorageOn() then
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_OPEN_BANK, OnOpenBank)
    else
        A.HideBankSide("bank")
    end
end

function A.SetStorage(on)
    A.Storage().on = on
    A.StorageListen()
    A.RefreshPicked()
    A.RefreshSets()
end
