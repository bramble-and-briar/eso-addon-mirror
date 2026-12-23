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
local BANKERS = { 267, 6376, 8994, 9743, 11097, 12413 }   -- the banker assistants
local MOVE_MS = 200   -- for the wait estimate only: each move waits for the game's answer
-- House storage chests you opened: [bag] = { name, items }. 2026.12.20.03 (Voracity: chest pieces
-- showed "not found" after a reload or relog): kept in saved data, so what a chest holds is still
-- known after a reload, a relog and on your other characters. The saved data is shared by every
-- account on the PC and chests belong to one account, so they are kept per account. It is what
-- the chest held the last time you opened it.
local function Chests()
    local st = A.Storage()
    st.chests = st.chests or {}
    local account = GetDisplayName()
    st.chests[account] = st.chests[account] or {}
    return st.chests[account]
end

local function Clean(text) return zo_strformat("<<1>>", text or "") end

function A.Storage()
    local sv = A.SV()
    if not sv.storage then sv.storage = { on = false, putBack = true, keepShared = false } end
    return sv.storage
end

function A.StorageOn() return A.IsOn() and A.Storage().on == true end

------------------------------------------------------------------------------
-- Telling copies apart
------------------------------------------------------------------------------
local sigs = {}

-- Same item and trait: a near match (another enchant or quality).
function A.ItemNear(link)
    return GetItemLinkItemId(link) .. ":" .. GetItemLinkTraitInfo(link)
end

-- Same item, trait, quality, enchant and level: an exact copy. (2026.12.15.47: level and champion
-- rank count too, so a lower level copy of a piece is a near match, not an exact one.)
function A.ItemSig(link)
    local sig = sigs[link]
    if not sig then
        sig = A.ItemNear(link) .. ":" .. GetItemLinkFunctionalQuality(link) .. ":" .. GetItemLinkAppliedEnchantId(link)
            .. ":" .. GetItemLinkRequiredLevel(link) .. ":" .. GetItemLinkRequiredChampionPoints(link)
        sigs[link] = sig
    end
    return sig
end

local function ChestName(bag)
    local id = GetCollectibleForBag(bag)
    local name = ""
    if id ~= 0 then
        name = GetCollectibleNickname(id)
        if name == "" then name = GetCollectibleName(id) end
    end
    if name == "" then return GetString(SI_FURYSARMORY_A_STORAGE_CHEST) end
    return Clean(name)
end

-- The bank bags items can move in and out of right now.
function A.OpenBags()
    if not IsBankOpen() then return {} end
    local bag = GetBankingBag()
    if bag == BAG_BANK then return { BAG_BANK, BAG_SUBSCRIBER_BANK } end
    if IsHouseBankBag(bag) then return { bag } end
    return {}
end

-- The game can't read a closed chest, so what a chest holds is kept from when it was open.
local function RememberChest(bag)
    local items = {}
    for slot = 0, GetBagSize(bag) - 1 do
        local link = GetItemLink(bag, slot)
        if link ~= "" then
            items[#items + 1] = { u = Id64ToString(GetItemUniqueId(bag, slot)), link = link }
        end
    end
    Chests()[bag] = { name = ChestName(bag), items = items }
end

local lastChest   -- the chest that is open (or was last), to read it once more as it closes

function A.RememberOpenChest()
    for _, bag in ipairs(A.OpenBags()) do
        if IsHouseBankBag(bag) then
            RememberChest(bag)
            lastChest = bag
        end
    end
end

-- 2026.12.15.47: pieces you moved by hand while the chest was open. Read again as it closes; a
-- read that comes back empty when the chest held something is not trusted (it may be shut already).
local function RememberClosingChest()
    local bag = lastChest
    lastChest = nil
    if not bag then return end
    local chests = Chests()
    local old = chests[bag]
    RememberChest(bag)
    if old and #old.items > 0 and #chests[bag].items == 0 then chests[bag] = old end
end

------------------------------------------------------------------------------
-- Where each piece of a variation comes from
------------------------------------------------------------------------------
-- Everything in your bag and, with Gear storage on, in your bank and the chests you opened:
-- { kind, bag, slot, link, u, where, id }. kind "bag", "open" (the bank or chest open now),
-- "bank" (your bank, closed) or "chest" (a chest opened earlier, closed now).
function A.OwnedItems()
    local items = {}
    local function Read(bag, kind, where)
        for slot = 0, GetBagSize(bag) - 1 do
            local link = GetItemLink(bag, slot)
            if link ~= "" then
                items[#items + 1] = { kind = kind, bag = bag, slot = slot, link = link, where = where,
                                      u = Id64ToString(GetItemUniqueId(bag, slot)), id = GetItemLinkItemId(link) }
            end
        end
    end
    Read(BAG_BACKPACK, "bag", GetString(SI_FURYSARMORY_BAG_2))
    if A.StorageOn() then
        local isOpen = {}
        for _, bag in ipairs(A.OpenBags()) do
            isOpen[bag] = true
            Read(bag, "open", IsHouseBankBag(bag) and ChestName(bag) or GetString(SI_LIBFURY_W_BANK))
        end
        -- your bank can be read from anywhere
        for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
            if not isOpen[bag] then Read(bag, "bank", GetString(SI_LIBFURY_W_BANK)) end
        end
        for bag, chest in pairs(Chests()) do
            if not isOpen[bag] then
                for _, it in ipairs(chest.items) do
                    items[#items + 1] = { kind = "chest", bag = bag, link = it.link, u = it.u, where = chest.name, id = GetItemLinkItemId(it.link) }
                end
            end
        end
    end
    return items
end

local REACH = { bag = true, later = true, open = true }   -- can be used in this load
local AWAY = { bank = true, chest = true }                -- waits for the bank or the chest

-- One entry per saved piece: { g = the piece, src, item, near }.
--   src "worn"    on, in its slot
--       "later"   worn in another slot (goes on once that slot is free)
--       "bag"     in your bag
--       "open"    in the bank or chest that is open now
--       "bank"    in your bank, which is closed
--       "chest"   in a chest you opened this session, which is closed
--       "missing" none of those
--   near = true: no exact copy anywhere, so one with another enchant or quality is used.
-- The second result is every copy that was looked at (for the side panel's copy counts).
-- items (optional): what A.OwnedItems() gave, so several plans in a row read the bags only once.
function A.GearPlan(target, items)
    local wornU, wornLink = {}, {}
    for _, e in ipairs(A.GEAR) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then wornU[e], wornLink[e] = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link end
    end
    local plan, todo, wantIds, kept = {}, {}, {}, {}
    for _, g in ipairs(target.gear or {}) do
        local p = { g = g }
        local link = wornLink[g.e]
        if wornU[g.e] == g.u or (link and A.ItemSig(link) == A.ItemSig(g.link)) then
            p.src, kept[g.e] = "worn", true
        else
            -- a near match already in this slot stays, unless an exact copy turns up below
            -- 2026.12.21.06 (Albert: "a choice to use near matches for each variation"): not when
            -- the variation is set to exact pieces only (snap.noNear)
            if not target.noNear and link and A.ItemNear(link) == A.ItemNear(g.link) then p.selfNear, kept[g.e] = true, true end
            todo[#todo + 1] = p
            wantIds[GetItemLinkItemId(g.link)] = true
        end
        plan[#plan + 1] = p
    end
    local pool = {}
    if #todo == 0 then return plan, pool end

    -- a copy of each piece worth a look, so "used" belongs to this plan alone
    local function Add(it)
        if wantIds[it.id] then
            pool[#pool + 1] = { kind = it.kind, bag = it.bag, slot = it.slot, link = it.link, u = it.u, where = it.where }
        end
    end
    items = items or A.OwnedItems()
    for _, it in ipairs(items) do
        if it.kind == "bag" then Add(it) end
    end
    for _, e in ipairs(A.GEAR) do
        if wornLink[e] and not kept[e] then
            Add({ kind = "later", bag = BAG_WORN, slot = e, link = wornLink[e], u = wornU[e], id = GetItemLinkItemId(wornLink[e]) })
        end
    end
    for _, it in ipairs(items) do
        if it.kind ~= "bag" then Add(it) end
    end

    local function ById(g, it) return it.u == g.u end
    local function BySig(g, it)
        it.sig = it.sig or A.ItemSig(it.link)
        return it.sig == A.ItemSig(g.link)
    end
    local function ByNear(g, it) return A.ItemNear(it.link) == A.ItemNear(g.link) end
    local function Pass(kinds, test, near)
        for _, p in ipairs(todo) do
            if not p.src then
                for _, it in ipairs(pool) do
                    if not it.used and kinds[it.kind] and test(p.g, it) then
                        it.used = true
                        p.src, p.item, p.near = it.kind, it, near
                        break
                    end
                end
            end
        end
    end
    -- the exact copy first, then any exact copy; one within reach before one that waits
    Pass(REACH, ById)
    Pass(REACH, BySig)
    Pass(AWAY, ById)
    Pass(AWAY, BySig)
    -- no exact copy anywhere: a near match
    for _, p in ipairs(todo) do
        if not p.src and p.selfNear then p.src, p.near = "worn", true end
    end
    if not target.noNear then
        Pass(REACH, ByNear, true)
        Pass(AWAY, ByNear, true)
    end
    for _, p in ipairs(todo) do p.src = p.src or "missing" end
    return plan, pool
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

------------------------------------------------------------------------------
-- Moving
------------------------------------------------------------------------------
local function Move(fromBag, fromSlot, toBag, toSlot)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, 1)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, 1)
    end
end

-- Where a piece taken out of the bank goes: the first empty bag slot.
function A.BagSlot()
    local slot = FindFirstEmptySlotInBag(BAG_BACKPACK)
    if slot then return BAG_BACKPACK, slot end
end

-- Where a piece put back goes: the open bank (its ESO Plus half when the first is full) or chest.
function A.DepositSlot()
    for _, bag in ipairs(A.OpenBags()) do
        if bag ~= BAG_SUBSCRIBER_BANK or IsESOPlusSubscriber() then
            local slot = FindFirstEmptySlotInBag(bag)
            if slot then return bag, slot end
        end
    end
end

-- One move at a time. moves = { { bag, slot, u } }, dest() gives the bag and slot to move to (nil:
-- no room), each(n) runs after every move, done(stopped) at the end.
-- 2026.12.15.47: the next move waits for the game's answer instead of a fixed time. The piece has
-- to show up in its new slot (looked at every 100 ms); when it hasn't after 3 seconds the move is
-- tried once more in a fresh slot, and after another 3 the run stops. It also stops when the bank
-- or chest is closed. stopped = "closed" or "slow", nil when the run went through.
--   alive() says whether the run is still wanted (the load or Store that started it is still on).
local storing = false   -- a Store run from the side window (no load is running then)
local storingAt = 0
local ANSWER_MS, LOOK_MS = 3000, 50   -- 2026.12.17.10: looks twice as often, so the next move starts sooner

function A.RunMoves(moves, dest, each, done, alive)
    local at = 0
    local Step   -- (written as a named function below)
    local function Arrived(m, toBag, toSlot)
        local there = GetItemUniqueId(toBag, toSlot)
        if there and Id64ToString(there) == m.u then return true end
        local here = GetItemUniqueId(m.bag, m.slot)
        return not here or Id64ToString(here) ~= m.u
    end
    local function Wait(m, toBag, toSlot, waited, second)
        if not alive() then done() return end
        if Arrived(m, toBag, toSlot) then Step() return end
        if #A.OpenBags() == 0 then done("closed") return end
        if waited >= ANSWER_MS then
            if second then done("slow") return end
            Step(m)   -- once more, in whatever slot is empty now
            return
        end
        zo_callLater(function() Wait(m, toBag, toSlot, waited + LOOK_MS, second) end, LOOK_MS)
    end
    -- again = the move to try once more
    function Step(again)
        local m = again
        if not m then
            at = at + 1
            m = moves[at]
        end
        if not m or not alive() then done() return end
        if #A.OpenBags() == 0 then done("closed") return end
        local id = GetItemUniqueId(m.bag, m.slot)
        if not id or Id64ToString(id) ~= m.u then Step() return end   -- no longer there
        local toBag, toSlot = dest()
        if not toBag or not toSlot then Step() return end   -- no room
        Move(m.bag, m.slot, toBag, toSlot)
        if each and not again then each(at) end
        zo_callLater(function() Wait(m, toBag, toSlot, LOOK_MS, again ~= nil) end, LOOK_MS)
    end
    Step()
end

function A.MoveTime(count) return count * MOVE_MS + 1000 end

-- Store (2026.12.15.42): moves pieces from your bag ({ bag, slot, u, name }) into the open bank
-- or chest. done(left) gets the names of the pieces that stayed in your bag.
-- 2026.12.15.47: says why when it can't start, and a Store that never finished (an error on the
-- way) no longer blocks the next one: after 30 seconds it is let go.
function A.StoreMoves(moves, done)
    if storing and GetFrameTimeSeconds() - storingAt > 30 then storing = false end
    if storing then A.Msg(GetString(SI_FURYSARMORY_STILL_STORING_TRY_AGAIN_IN_A)) return end
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    if #A.OpenBags() == 0 then A.Msg(GetString(SI_FURYSARMORY_THE_BANK_IS_CLOSED_SO_NOTHING)) return end
    storing, storingAt = true, GetFrameTimeSeconds()
    A.RunMoves(moves, A.DepositSlot, nil, function(stopped)
        zo_callLater(function()
            storing = false
            local left = {}
            for _, m in ipairs(moves) do
                local id = GetItemUniqueId(m.bag, m.slot)
                if id and Id64ToString(id) == m.u then left[#left + 1] = m.name end
            end
            done(left, stopped)
        end, 800)
    end, function() return storing end)
end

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
function A.BankerOwned()
    for _, id in ipairs(BANKERS) do
        if IsCollectibleUnlocked(id) then return id end
    end
end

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
        A.RememberOpenChest()
        BankOpened()
        A.RefreshChecklist(true)
        A.RefreshPicked()
        A.RefreshSets()
        A.ShowBankSide()
    end, 500)
end

local function OnCloseBank()
    RememberClosingChest()
    A.HideBankSide("bank")
end

-- Only while Fury's Armory Toolset and Gear storage are both on. Off means off: no events.
function A.StorageListen()
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_OPEN_BANK)
    EVENT_MANAGER:UnregisterForEvent(EVENTS, EVENT_CLOSE_BANK)
    if A.StorageOn() then
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_OPEN_BANK, OnOpenBank)
        EVENT_MANAGER:RegisterForEvent(EVENTS, EVENT_CLOSE_BANK, OnCloseBank)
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
