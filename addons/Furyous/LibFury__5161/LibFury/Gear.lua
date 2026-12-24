-- LibFury: gear sets, carry kits and groups for every Fury addon, so a player can use them without
-- installing the whole Armory Toolset.
local L = LibFury
local G = { hosts = {} }
L.Gear = G

local NAME = "LibFury_Gear"
local KEYS = 5
local BANKERS = { 267, 6376, 8994, 9743, 11097, 12413 }

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- Saved data lives in LibFury_Saved.gear (sets, groups, opts, chests). The layout is in
-- docs/CODE-NOTES.md.
local function Saved()
    L.sv = L.sv or LibFury_Saved
    if L.sv == nil then LibFury_Saved = {} L.sv = LibFury_Saved end
    local g = L.sv.gear
    if not g then
        g = {}
        L.sv.gear = g
    end
    return g
end

local function RemoveValue(list, value)
    for i = #(list or {}), 1, -1 do
        if list[i] == value then table.remove(list, i) end
    end
end

local function HasValue(list, value)
    for _, v in ipairs(list or {}) do
        if v == value then return true end
    end
    return false
end

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end

-- seed: the table an addon kept its sets in before (Fury's Armory Toolset's gearSets). It is copied
-- once, while LibFury has none of its own yet; the addon's copy stays as a backup.
function G.Store(seed)
    local g = Saved()
    g.sets, g.groups = g.sets or {}, g.groups or {}
    g.nextSet, g.nextGroup = g.nextSet or 1, g.nextGroup or 1
    if seed and not g.seeded then
        g.seeded = true
        local old = seed.gearSets
        if old and old.sets and next(g.sets) == nil and next(g.groups) == nil then
            g.sets, g.groups = Copy(old.sets), Copy(old.groups or {})
            g.nextSet, g.nextGroup = old.nextSet or 1, old.nextGroup or 1
        end
    end
    return g
end

function G.Opts()
    local g = Saved()
    g.opts = g.opts or {}
    g.opts.keys = g.opts.keys or {}
    return g.opts
end

function G.Sets() return G.Store().sets end
function G.Groups() return G.Store().groups end

function G.NewSetId()
    local g = G.Store()
    local id = g.nextSet
    g.nextSet = id + 1
    return id
end

function G.NewGroupId()
    local g = G.Store()
    local id = g.nextGroup
    g.nextGroup = id + 1
    return id
end

function G.IsKit(set) return set ~= nil and set.kit == true end
function G.IsCarry(group) return group ~= nil and group.carry == true end

-- Hosts
function G:AddHost(host)
    self.hosts[#self.hosts + 1] = host
    self:HostChanged()
end

-- The first host that is turned on: it lends its look and its chat line.
local function Host()
    for _, h in ipairs(G.hosts) do
        if h.active() then return h end
    end
end

function G.Active() return Host() ~= nil end

local function T()
    local h = Host() or G.hosts[1]
    return h and h.T
end

local function Msg(text)
    local h = Host() or G.hosts[1]
    if h and h.chat then h.chat(text) end
end

local function Busy()
    if G.moving then return true end
    for _, h in ipairs(G.hosts) do
        if h.busy and h.busy() then return true end
    end
    return false
end

local function Changed()
    for _, h in ipairs(G.hosts) do
        if h.changed then h.changed() end
    end
    G.RefreshSide()
    G.RefreshEdit()
end
G.Changed = Changed

-- Pieces
-- every slot a set can hold, top to bottom as the character window shows them
G.SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local FITS = {
    [EQUIP_TYPE_HEAD] = { EQUIP_SLOT_HEAD }, [EQUIP_TYPE_SHOULDERS] = { EQUIP_SLOT_SHOULDERS },
    [EQUIP_TYPE_CHEST] = { EQUIP_SLOT_CHEST }, [EQUIP_TYPE_HAND] = { EQUIP_SLOT_HAND },
    [EQUIP_TYPE_WAIST] = { EQUIP_SLOT_WAIST }, [EQUIP_TYPE_LEGS] = { EQUIP_SLOT_LEGS },
    [EQUIP_TYPE_FEET] = { EQUIP_SLOT_FEET }, [EQUIP_TYPE_NECK] = { EQUIP_SLOT_NECK },
    [EQUIP_TYPE_RING] = { EQUIP_SLOT_RING1, EQUIP_SLOT_RING2 },
    [EQUIP_TYPE_ONE_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF },
    [EQUIP_TYPE_MAIN_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_BACKUP_MAIN },
    [EQUIP_TYPE_TWO_HAND] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_BACKUP_MAIN },
    [EQUIP_TYPE_OFF_HAND] = { EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_OFF },
}
G.FITS = FITS
local OFF_OF = { [EQUIP_SLOT_MAIN_HAND] = EQUIP_SLOT_OFF_HAND, [EQUIP_SLOT_BACKUP_MAIN] = EQUIP_SLOT_BACKUP_OFF }

-- The slots a piece can go in (none for anything that isn't gear, or is a companion's).
function G.SlotsFor(link)
    if link == "" or GetItemLinkActorCategory(link) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then return nil end
    return FITS[GetItemLinkEquipType(link)]
end

function G.PieceFits(link, e)
    for _, slot in ipairs(G.SlotsFor(link) or {}) do
        if slot == e then return true end
    end
    return false
end

-- "Rubedo Leather Jack, Training"
function G.PieceText(link)
    local text = Clean(GetItemLinkName(link))
    local trait = GetItemLinkTraitInfo(link)
    if trait ~= ITEM_TRAIT_TYPE_NONE then
        text = text .. ", " .. Clean(GetString("SI_ITEMTRAITTYPE", trait))
    end
    return text
end

function G.SlotName(e) return Clean(GetString("SI_EQUIPSLOT", e)) end

local sigs = {}

-- Same item and trait: a near match (another enchant or quality).
function G.ItemNear(link)
    return GetItemLinkItemId(link) .. ":" .. GetItemLinkTraitInfo(link)
end

-- Same item, trait, quality, enchant and level: an exact copy.
function G.ItemSig(link)
    local sig = sigs[link]
    if not sig then
        sig = G.ItemNear(link) .. ":" .. GetItemLinkFunctionalQuality(link) .. ":" .. GetItemLinkAppliedEnchantId(link)
            .. ":" .. GetItemLinkRequiredLevel(link) .. ":" .. GetItemLinkRequiredChampionPoints(link)
        sigs[link] = sig
    end
    return sig
end

-- Bank and storage chests
-- House storage chests can't be read closed, so what each held when it was last open is kept,
-- per account (the saved file is shared by every account on the PC).
function G.Chests()
    local g = Saved()
    g.chests = g.chests or {}
    local account = GetDisplayName()
    g.chests[account] = g.chests[account] or {}
    return g.chests[account]
end

-- seed: chests an addon kept before (the Armory Toolset's), copied once per account.
function G.SeedChests(old)
    if not old then return end
    local g = Saved()
    g.chests = g.chests or {}
    for account, bags in pairs(old) do
        if g.chests[account] == nil then g.chests[account] = Copy(bags) end
    end
end

local function ChestName(bag)
    local id = GetCollectibleForBag(bag)
    local name = ""
    if id ~= 0 then
        name = GetCollectibleNickname(id)
        if name == "" then name = GetCollectibleName(id) end
    end
    if name == "" then return GetString(SI_LIBFURY_GEAR_A_STORAGE_CHEST) end
    return Clean(name)
end

-- The bank bags items can move in and out of right now.
function G.OpenBags()
    if not IsBankOpen() then return {} end
    local bag = GetBankingBag()
    if bag == BAG_BANK then return { BAG_BANK, BAG_SUBSCRIBER_BANK } end
    if IsHouseBankBag(bag) then return { bag } end
    return {}
end

local function RememberChest(bag)
    local items = {}
    for slot = 0, GetBagSize(bag) - 1 do
        local link = GetItemLink(bag, slot)
        if link ~= "" then
            items[#items + 1] = { u = Id64ToString(GetItemUniqueId(bag, slot)), link = link }
        end
    end
    G.Chests()[bag] = { name = ChestName(bag), items = items }
end

local lastChest
function G.RememberOpenChest()
    for _, bag in ipairs(G.OpenBags()) do
        if IsHouseBankBag(bag) then
            RememberChest(bag)
            lastChest = bag
        end
    end
end

-- Read once more as it closes; an empty read of a chest that held something is not trusted.
function G.RememberClosingChest()
    local bag = lastChest
    lastChest = nil
    if not bag then return end
    local chests = G.Chests()
    local old = chests[bag]
    RememberChest(bag)
    if old and #old.items > 0 and #chests[bag].items == 0 then chests[bag] = old end
end

-- Everything in your bag and, with withBank, your bank and the chests you opened:
-- { kind, bag, slot, link, u, where, id }. kind "bag", "open" (the bank or chest open now),
-- "bank" (your bank, closed) or "chest" (a chest opened earlier, closed now).
local function AddClosedChests(items, isOpen)
    for bag, chest in pairs(G.Chests()) do
        if not isOpen[bag] then
            for _, it in ipairs(chest.items) do
                items[#items + 1] = { kind = "chest", bag = bag, link = it.link, u = it.u, where = chest.name,
                    id = GetItemLinkItemId(it.link) }
            end
        end
    end
end

function G.OwnedItems(withBank)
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
    Read(BAG_BACKPACK, "bag", GetString(SI_LIBFURY_GEAR_BAG))
    if withBank then
        local isOpen = {}
        for _, bag in ipairs(G.OpenBags()) do
            isOpen[bag] = true
            Read(bag, "open", IsHouseBankBag(bag) and ChestName(bag) or GetString(SI_LIBFURY_W_BANK))
        end
        -- your bank can be read from anywhere
        for _, bag in ipairs({ BAG_BANK, BAG_SUBSCRIBER_BANK }) do
            if not isOpen[bag] then Read(bag, "bank", GetString(SI_LIBFURY_W_BANK)) end
        end
        AddClosedChests(items, isOpen)
    end
    return items
end

-- Where each piece is
local REACH = { bag = true, later = true, open = true }   -- can be used now
local AWAY = { bank = true, chest = true }                -- waits for the bank or the chest

-- One entry per piece: { g = the piece, src, item, near }.
--   src "worn" on, in its slot; "later" worn in another slot; "bag"; "open" (the bank or chest
--   open now); "bank" (closed); "chest" (opened earlier, closed now); "missing".
function G.GearPlan(target, items)
    local wornU, wornLink = {}, {}
    for _, e in ipairs(G.SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then wornU[e], wornLink[e] = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link end
    end
    local plan, todo, wantIds, kept = {}, {}, {}, {}
    for _, g in ipairs(target.gear or {}) do
        local p = { g = g }
        local link = wornLink[g.e]
        if not kept[g.e] and (wornU[g.e] == g.u or (link and G.ItemSig(link) == G.ItemSig(g.link))) then
            p.src, kept[g.e] = "worn", true
        else
            if not target.noNear and not kept[g.e] and link and G.ItemNear(link) == G.ItemNear(g.link) then
                p.selfNear, kept[g.e] = true, true
            end
            todo[#todo + 1] = p
            wantIds[GetItemLinkItemId(g.link)] = true
        end
        plan[#plan + 1] = p
    end
    local pool = {}
    if #todo == 0 then return plan, pool end
    local function Add(it)
        if wantIds[it.id] then
            pool[#pool + 1] = { kind = it.kind, bag = it.bag, slot = it.slot, link = it.link, u = it.u, where = it.where }
        end
    end
    items = items or G.OwnedItems(true)
    for _, it in ipairs(items) do
        if it.kind == "bag" then Add(it) end
    end
    for _, e in ipairs(G.SLOTS) do
        if wornLink[e] and not kept[e] then
            Add({ kind = "later", bag = BAG_WORN, slot = e, link = wornLink[e], u = wornU[e], id = GetItemLinkItemId(wornLink[e]) })
        end
    end
    for _, it in ipairs(items) do
        if it.kind ~= "bag" then Add(it) end
    end
    local function ById(g, it) return it.u == g.u end
    local function BySig(g, it)
        it.sig = it.sig or G.ItemSig(it.link)
        return it.sig == G.ItemSig(g.link)
    end
    local function ByNear(g, it) return G.ItemNear(it.link) == G.ItemNear(g.link) end
    local function Take(p, kinds, test, near)
        for _, it in ipairs(pool) do
            if not it.used and kinds[it.kind] and test(p.g, it) then
                it.used = true
                p.src, p.item, p.near = it.kind, it, near
                return
            end
        end
    end
    local function Pass(kinds, test, near)
        for _, p in ipairs(todo) do
            if not p.src then Take(p, kinds, test, near) end
        end
    end
    Pass(REACH, ById)
    Pass(REACH, BySig)
    Pass(AWAY, ById)
    Pass(AWAY, BySig)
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

-- A kit's pieces are planned exact: a near match is not the piece you carry.
local function PlanOf(gear, items, exact)
    return G.GearPlan({ gear = gear, noNear = exact }, items)
end

-- What a row holds
-- The pieces of a list of sets, slot by slot; a later set wins a slot an earlier one has.
function G.StackPieces(list)
    local all, bySlot = G.Sets(), {}
    for _, id in ipairs(list or {}) do
        local set = all[id]
        if set and not set.kit then
            for _, g in ipairs(set.gear or {}) do bySlot[g.e] = { e = g.e, u = g.u, link = g.link } end
        end
    end
    local out = {}
    for _, e in ipairs(G.SLOTS) do
        if bySlot[e] then out[#out + 1] = bySlot[e] end
    end
    return out
end

-- Every piece of every set of a carry only group, each copy once.
local function AllPieces(list)
    local all, out, seen = G.Sets(), {}, {}
    for _, id in ipairs(list or {}) do
        for _, g in ipairs(all[id] and all[id].gear or {}) do
            if not seen[g.u] then
                seen[g.u] = true
                out[#out + 1] = { e = g.e, u = g.u, link = g.link }
            end
        end
    end
    return out
end

-- kind "sets" or "groups": the pieces, whether they are carried (never worn as a whole), the name.
function G.GearOf(kind, id)
    if kind == "sets" then
        local set = G.Sets()[id]
        if not set then return {} end
        return set.gear or {}, set.kit == true, set.name
    end
    local group = G.Groups()[id]
    if not group then return {} end
    if group.carry then return AllPieces(group.list), true, group.name end
    return G.StackPieces(group.list), false, group.name
end

-- Is the piece in any gear set? Only such pieces ever go back into the bank.
function G.InSets(u, link)
    local sig = G.ItemSig(link)
    for _, set in pairs(G.Sets()) do
        for _, g in ipairs(set.gear or {}) do
            if g.u == u or (g.link and G.ItemSig(g.link) == sig) then return true end
        end
    end
    return false
end

-- Moving
function G.Move(fromBag, fromSlot, toBag, toSlot)
    if IsProtectedFunction("RequestMoveItem") then
        CallSecureProtected("RequestMoveItem", fromBag, fromSlot, toBag, toSlot, 1)
    else
        RequestMoveItem(fromBag, fromSlot, toBag, toSlot, 1)
    end
end

function G.BagSlot()
    local slot = FindFirstEmptySlotInBag(BAG_BACKPACK)
    if slot then return BAG_BACKPACK, slot end
end

-- The open bank (its second half only with ESO Plus) or chest.
function G.DepositSlot()
    for _, bag in ipairs(G.OpenBags()) do
        if bag ~= BAG_SUBSCRIBER_BANK or IsESOPlusSubscriber() then
            local slot = FindFirstEmptySlotInBag(bag)
            if slot then return bag, slot end
        end
    end
end

-- One move at a time; each waits for the piece to arrive (3 s, then once more in a fresh slot).
-- moves = { { bag, slot, u } }, dest() -> bag, slot (nil: no room, the move is skipped),
-- each(n) after every move, done(stopped) at the end: stopped "closed", "slow" or nil.
local ANSWER_MS, LOOK_MS = 3000, 50
function G.RunMoves(moves, dest, each, done, alive)
    local at = 0
    local Step
    local function Arrived(m, toBag, toSlot)
        local there = GetItemUniqueId(toBag, toSlot)
        if there and Id64ToString(there) == m.u then return true end
        local here = GetItemUniqueId(m.bag, m.slot)
        return not here or Id64ToString(here) ~= m.u
    end
    local function Wait(m, toBag, toSlot, waited, second)
        if not alive() then done() return end
        if Arrived(m, toBag, toSlot) then Step() return end
        if #G.OpenBags() == 0 then done("closed") return end
        if waited >= ANSWER_MS then
            if second then done("slow") return end
            Step(m)
            return
        end
        zo_callLater(function() Wait(m, toBag, toSlot, waited + LOOK_MS, second) end, LOOK_MS)
    end
    function Step(again)
        local m = again
        if not m then
            at = at + 1
            m = moves[at]
        end
        if not m or not alive() then done() return end
        if #G.OpenBags() == 0 then done("closed") return end
        local id = GetItemUniqueId(m.bag, m.slot)
        if not id or Id64ToString(id) ~= m.u then Step() return end
        local toBag, toSlot = dest()
        if not toBag or not toSlot then Step() return end
        G.Move(m.bag, m.slot, toBag, toSlot)
        if each and not again then each(at) end
        zo_callLater(function() Wait(m, toBag, toSlot, LOOK_MS, again ~= nil) end, LOOK_MS)
    end
    Step()
end

-- A run of moves between your bag and the open bank. done(left, stopped): the names of the
-- pieces that did not move. A run that never finished (an error on the way) is let go after 30 s.
local movingAt = 0
local function Run(moves, dest, done)
    if G.moving and GetFrameTimeSeconds() - movingAt > 30 then G.moving = false end
    if G.moving then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    G.moving, movingAt = true, GetFrameTimeSeconds()
    G.RunMoves(moves, dest, nil, function(stopped)
        zo_callLater(function()
            G.moving = false
            local left = {}
            for _, m in ipairs(moves) do
                local id = GetItemUniqueId(m.bag, m.slot)
                if id and Id64ToString(id) == m.u then left[#left + 1] = m.name end
            end
            done(left, stopped)
        end, 800)
    end, function() return G.moving end)
end

-- Bag to the open bank or chest (the Armory Toolset's Store uses it too).
function G.StoreMoves(moves, done)
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_THE_BANK_IS_CLOSED)) return end
    Run(moves, G.DepositSlot, done)
end

function G.Storing() return G.moving == true end

local function Says(stopped, left, moved, total, okId, name)
    if stopped == "closed" then
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CLOSED_BEFORE_DONE), moved, total, table.concat(left, ", ")))
    elseif stopped == "slow" then
        Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NO_ANSWER), moved, total, table.concat(left, ", ")))
    elseif #left > 0 then
        return false
    else
        Msg(zo_strformat(GetString(okId), moved, name))
    end
    return true
end

-- Take out, Store, Wear
-- Take out: the pieces in the open bank or chest go into your bag.
function G.TakeOut(gear, name, exact)
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_OPEN_THE_BANK)) return end
    local moves = {}
    for _, p in ipairs(PlanOf(gear, nil, exact)) do
        if p.src == "open" then
            moves[#moves + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = G.PieceText(p.item.link) }
        end
    end
    if #moves == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOTHING_TO_TAKE_OUT), name)) return end
    Run(moves, G.BagSlot, function(left, stopped)
        if not Says(stopped, left, #moves - #left, #moves, SI_LIBFURY_GEAR_TOOK_OUT, name) then
            Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_BAG_FULL), #moves - #left, #moves, table.concat(left, ", ")))
        end
        G.RememberOpenChest()
        Changed()
    end)
end

-- Store: the pieces in your bag go into the open bank or chest. Pieces you wear come off first,
-- after a question that names them. quiet: no question when nothing you wear comes off.
function G.StoreGear(gear, name, exact, quiet)
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_OPEN_THE_BANK)) return end
    local moves, names, worn, wornNames = {}, {}, {}, {}
    for _, p in ipairs(PlanOf(gear, nil, exact)) do
        if p.src == "bag" then
            local text = G.PieceText(p.item.link)
            moves[#moves + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = text }
            names[#names + 1] = text
        elseif p.src == "worn" or p.src == "later" then
            local slot = p.src == "later" and p.item.slot or p.g.e
            local link = GetItemLink(BAG_WORN, slot)
            local uid = GetItemUniqueId(BAG_WORN, slot)
            if link ~= "" and uid then
                local text = G.PieceText(link)
                worn[#worn + 1] = { slot = slot, u = Id64ToString(uid), name = text }
                wornNames[#wornNames + 1] = text
            end
        end
    end
    local total = #moves + #worn
    if total == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOTHING_TO_STORE), name)) return end
    local function Go()
        Run(moves, G.DepositSlot, function(left, stopped)
            if not Says(stopped, left, #moves - #left, #moves, SI_LIBFURY_GEAR_STORED, name) then
                Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_BANK_FULL), #moves - #left, #moves, table.concat(left, ", ")))
            end
            G.RememberOpenChest()
            Changed()
        end)
    end
    local function Start()
        if #G.OpenBags() == 0 then Msg(GetString(SI_LIBFURY_GEAR_THE_BANK_IS_CLOSED)) return end
        if #worn == 0 then Go() return end
        T().Paced(worn, function(w) RequestUnequipItem(BAG_WORN, w.slot) end, 250, function()
            zo_callLater(function()
                local stuck = {}
                for _, w in ipairs(worn) do
                    local found
                    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                        local uid = GetItemUniqueId(BAG_BACKPACK, slot)
                        if uid and Id64ToString(uid) == w.u then
                            found = true
                            moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = w.u, name = w.name }
                            break
                        end
                    end
                    if not found then stuck[#stuck + 1] = w.name end
                end
                if #stuck > 0 then
                    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_DID_NOT_COME_OFF), table.concat(stuck, ", ")))
                end
                if #moves > 0 then Go() end
            end, 900)
        end)
    end
    if quiet and #worn == 0 then Start() return end
    local text = zo_strformat(GetString(SI_LIBFURY_GEAR_STORE_ASK), total, name)
    if #names > 0 then
        text = text .. "\n\n" .. GetString(SI_LIBFURY_GEAR_FROM_YOUR_BAG) .. "\n" .. table.concat(names, "\n")
    end
    if #wornNames > 0 then
        text = text .. "\n\n" .. GetString(SI_LIBFURY_GEAR_YOU_WEAR_THESE) .. "\n" .. table.concat(wornNames, "\n")
    end
    T().Confirm(GetString(SI_LIBFURY_GEAR_STORE), text, zo_strformat(GetString(SI_LIBFURY_GEAR_STORE_N), total), Start)
end

-- Wear without the Armory Toolset: pieces out of the open bank, then on (two passes, so a piece
-- you wear in another slot is picked up once it came off), then the pieces it replaced that
-- belong to a gear set back into the open bank.
local function SimpleWear(gear, name)
    if IsUnitInCombat("player") then Msg(GetString(SI_LIBFURY_GEAR_AFTER_THE_FIGHT)) return end
    local before = {}
    for _, e in ipairs(G.SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            before[#before + 1] = { u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link = link }
        end
    end
    local function AddBagMoves(moves, b)
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local uid = GetItemUniqueId(BAG_BACKPACK, slot)
            if uid and Id64ToString(uid) == b.u then
                moves[#moves + 1] = { bag = BAG_BACKPACK, slot = slot, u = b.u, name = G.PieceText(b.link) }
            end
        end
    end
    local function PutBack()
        if #G.OpenBags() == 0 then Changed() return end
        local wanted, moves = {}, {}
        for _, g in ipairs(gear) do wanted[g.u] = true end
        for _, b in ipairs(before) do
            if not wanted[b.u] and G.InSets(b.u, b.link) then AddBagMoves(moves, b) end
        end
        if #moves == 0 then Changed() return end
        Run(moves, G.DepositSlot, function() G.RememberOpenChest() Changed() end)
    end
    local function Equip(second)
        local list = {}
        for _, p in ipairs(PlanOf(gear)) do
            if p.src == "bag" then list[#list + 1] = { slot = p.item.slot, e = p.g.e, u = p.item.u } end
        end
        -- a two-handed weapon goes on first, then whatever goes in the other hand
        table.sort(list, function(a, b) return (OFF_OF[a.e] and 0 or 1) < (OFF_OF[b.e] and 0 or 1) end)
        T().Paced(list, function(m)
            local uid = GetItemUniqueId(BAG_BACKPACK, m.slot)
            if uid and Id64ToString(uid) == m.u then RequestEquipItem(BAG_BACKPACK, m.slot, BAG_WORN, m.e) end
        end, 120, function()
            zo_callLater(function()
                if not second then Equip(true) return end
                local missing = {}
                for _, p in ipairs(PlanOf(gear)) do
                    if p.src ~= "worn" then
                        missing[#missing + 1] = G.PieceText(p.g.link) .. " ("
                            .. (p.item and p.item.where or GetString(SI_LIBFURY_GEAR_NOT_FOUND)) .. ")"
                    end
                end
                if #missing > 0 then
                    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_NOT_ALL_ON), name, table.concat(missing, ", ")))
                else
                    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_IS_ON), name))
                end
                PutBack()
            end, 700)
        end)
    end
    local out = {}
    for _, p in ipairs(PlanOf(gear)) do
        if p.src == "open" then
            out[#out + 1] = { bag = p.item.bag, slot = p.item.slot, u = p.item.u, name = G.PieceText(p.item.link) }
        end
    end
    if #out == 0 then Equip(false) return end
    Run(out, G.BagSlot, function() Equip(false) end)
end

-- Wear a set or group: by the host that wears sets itself (the Armory Toolset: set check, mythic
-- rule, its checklist), else here.
function G.Wear(kind, id)
    local gear, carried, name = G.GearOf(kind, id)
    if not name then return end
    if carried then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), name)) return end
    if #gear == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_HAS_NO_PIECES), name)) return end
    for _, h in ipairs(G.hosts) do
        if h.wear and h.active() then h.wear(kind, id) return end
    end
    if Busy() then Msg(GetString(SI_LIBFURY_GEAR_STILL_MOVING)) return end
    SimpleWear(gear, name)
end

-- Making and changing sets
local function TakenNames(list)
    local taken = {}
    for _, x in pairs(list) do taken[zo_strlower(x.name)] = true end
    return taken
end

-- A name not taken yet ("Training gear 2").
function G.FreeName(list, name)
    local taken = TakenNames(list)
    local try, n = name, 1
    while taken[zo_strlower(try)] do
        n = n + 1
        try = name .. " " .. n
    end
    return try
end

local KIND_SLOTS = {
    armor   = { EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET },
    jewelry = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND,
                EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF },
    monster = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS },
}
local JEWELRY_NO_BACK = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }
local function SlotKey(slots)
    local copy = {}
    for i, e in ipairs(slots or {}) do copy[i] = e end
    table.sort(copy)
    return table.concat(copy, ",")
end
function G.KindOf(slots, kit)
    if kit then return "kit" end
    local key = SlotKey(slots)
    for kind, list in pairs(KIND_SLOTS) do
        if SlotKey(list) == key then return kind end
    end
    if SlotKey(JEWELRY_NO_BACK) == key then return "jewelry" end
    return "custom"
end

function G.NewSet(name, kit, tags)
    local id = G.NewSetId()
    local sets = G.Sets()
    sets[id] = { id = id, name = G.FreeName(sets, name), kind = kit and "kit" or "custom", slots = {}, gear = {}, at = os.time(),
                 tags = tags or {}, kit = kit or nil }
    return id
end

-- The slot of a gear set a bag piece goes in: one of the set's own slots that is still empty, else
-- any empty slot it fits, else the first it fits.
local function PickSlot(fits, set)
    local have, slots = {}, {}
    for _, g in ipairs(set.gear) do have[g.e] = g end
    for _, s in ipairs(set.slots or {}) do slots[s] = true end
    for _, s in ipairs(fits) do
        if slots[s] and not have[s] then return s end
    end
    for _, s in ipairs(fits) do
        if not have[s] then return s end
    end
    return fits[1]
end

-- Puts a piece in slot e of a gear set: it replaces what the set had there, and the set gains the slot.
local function SetPiece(set, e, u, link)
    for i = #set.gear, 1, -1 do
        if set.gear[i].e == e then table.remove(set.gear, i) end
    end
    set.gear[#set.gear + 1] = { e = e, u = u, link = link }
    if not HasValue(set.slots, e) then
        set.slots = set.slots or {}
        set.slots[#set.slots + 1] = e
    end
end

-- Adds the piece in bag/slot to a set. A kit takes it as one more piece; a gear set puts it in
-- the slot it fits (an empty one first), adding that slot when the set has none for it.
function G.AddPiece(id, bag, slot)
    local set = G.Sets()[id]
    local link = GetItemLink(bag, slot)
    local fits = G.SlotsFor(link)
    if not set or not fits then return end
    local u = Id64ToString(GetItemUniqueId(bag, slot))
    set.gear = set.gear or {}
    for _, g in ipairs(set.gear) do
        if g.u == u then
            Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_ALREADY_IN), G.PieceText(link), set.name))
            return
        end
    end
    local e = (bag == BAG_WORN) and slot or fits[1]
    if set.kit then
        set.gear[#set.gear + 1] = { e = e, u = u, link = link }
    else
        if bag ~= BAG_WORN then e = PickSlot(fits, set) end
        SetPiece(set, e, u, link)
        set.kind = G.KindOf(set.slots)
    end
    G.Opts().last = id
    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_ADDED), G.PieceText(link), set.name, #set.gear))
    Changed()
end

function G.RemovePiece(id, u)
    local set = G.Sets()[id]
    if not set then return end
    for i = #(set.gear or {}), 1, -1 do
        local g = set.gear[i]
        if g.u == u then
            table.remove(set.gear, i)
            if not set.kit then
                RemoveValue(set.slots, g.e)
                set.kind = G.KindOf(set.slots)
            end
            Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_REMOVED), G.PieceText(g.link), set.name))
        end
    end
    Changed()
end

-- What you wear, as pieces of a kit (adds the ones it doesn't have) or of a new gear set.
function G.AddWorn(id)
    local set = G.Sets()[id]
    if not set then return end
    local have, added = {}, 0
    set.gear = set.gear or {}
    for _, g in ipairs(set.gear) do have[g.u] = true end
    for _, e in ipairs(G.SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        local u = link ~= "" and Id64ToString(GetItemUniqueId(BAG_WORN, e))
        if u and not have[u] then
            if set.kit then
                set.gear[#set.gear + 1] = { e = e, u = u, link = link }
            else
                SetPiece(set, e, u, link)
            end
            added = added + 1
        end
    end
    if not set.kit then set.kind = G.KindOf(set.slots) end
    Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_ADDED_WORN), added, set.name))
    Changed()
end

-- Deletes a set: groups that hold it let go of it. drop(id): the host lets go too (variations).
function G.DeleteSet(id)
    for _, group in pairs(G.Groups()) do RemoveValue(group.list, id) end
    for _, h in ipairs(G.hosts) do
        if h.dropSet then h.dropSet(id) end
    end
    G.Sets()[id] = nil
    local o = G.Opts()
    if o.last == id then o.last = nil end
    for n = 1, KEYS do
        local k = o.keys[n]
        if k and k.kind == "sets" and k.id == id then o.keys[n] = nil end
    end
    Changed()
end

function G.DeleteGroup(id)
    G.Groups()[id] = nil
    local o = G.Opts()
    for n = 1, KEYS do
        local k = o.keys[n]
        if k and k.kind == "groups" and k.id == id then o.keys[n] = nil end
    end
    Changed()
end

-- The Gear key a set or group has (1 to 5), or nil.
function G.KeyOf(kind, id)
    for n = 1, KEYS do
        local k = G.Opts().keys[n]
        if k and k.kind == kind and k.id == id then return n end
    end
end

function G.SetKey(kind, id, n)
    local keys = G.Opts().keys
    for i = 1, KEYS do
        local k = keys[i]
        if k and k.kind == kind and k.id == id then keys[i] = nil end
    end
    if n then keys[n] = { kind = kind, id = id } end
end

-- Where a row's pieces are, in a few words: "On now", or a count per place by its name
function G.Where(gear, items, carried)
    if #gear == 0 then return GetString(SI_LIBFURY_GEAR_NO_PIECES), false end
    local on, missing = 0, 0
    local count, order, color = {}, {}, {}
    local function Add(place, tint)
        if not count[place] then
            count[place], color[place] = 0, tint
            order[#order + 1] = place
        end
        count[place] = count[place] + 1
    end
    for _, p in ipairs(PlanOf(gear, items, carried)) do
        if p.src == "worn" or p.src == "later" then on = on + 1
        elseif p.src == "missing" then missing = missing + 1
        elseif p.src == "bag" then Add(GetString(SI_LIBFURY_GEAR_BAG), "5CC2FF")
        else Add(p.item.where, "FFC857") end
    end
    if on == #gear and not carried then return GetString(SI_LIBFURY_GEAR_ON_NOW), true end
    local hex = T() and T().HEX or { BAD = "FF6B86", GOOD = "5EE6A0" }
    local parts = {}
    if missing > 0 then
        parts[#parts + 1] = zo_strformat(GetString(SI_LIBFURY_GEAR_C_NOT_FOUND), hex.BAD, missing)
    end
    for _, place in ipairs(order) do
        parts[#parts + 1] = zo_strformat(GetString(SI_LIBFURY_GEAR_C_IN), color[place], count[place], place)
    end
    if on > 0 then parts[#parts + 1] = zo_strformat(GetString(SI_LIBFURY_GEAR_C_ON), hex.GOOD, on) end
    return table.concat(parts, ", "), false
end

-- Gear keys 1 to 5
--   A gear set or group: wear it. A kit or carry only group at the open bank: take it out when
--   any of it is in that bank, else store it.
function G.Key(n)
    if not G.Active() then return end
    local k = G.Opts().keys[n]
    local gear, carried, name
    if k then gear, carried, name = G.GearOf(k.kind, k.id) end
    if not name then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_KEY_FREE), n)) return end
    if not carried then G.Wear(k.kind, k.id) return end
    if #G.OpenBags() == 0 then Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_OPEN_BANK_FOR), name)) return end
    for _, p in ipairs(PlanOf(gear, nil, true)) do
        if p.src == "open" then G.TakeOut(gear, name, true) return end
    end
    G.StoreGear(gear, name, true, true)
end

-- Your banker assistant
function G.BankerOwned()
    for _, id in ipairs(BANKERS) do
        if IsCollectibleUnlocked(id) then return id end
    end
end

-- Right-click a piece. Needs LibCustomMenu; registered the first time it is turned on (LibCustomMenu
-- can't take a menu back, so the menu then looks at the switch).
local menuDone = false
local function MenuOn() return G.Active() and G.Opts().menu == true end

local function OnItemMenu(inventorySlot)
    if not MenuOn() then return end
    local bag, slot = ZO_Inventory_GetBagAndIndex(inventorySlot)
    if not bag or not slot then return end
    local link = GetItemLink(bag, slot)
    if not G.SlotsFor(link) then return end
    local uid = GetItemUniqueId(bag, slot)
    if not uid then return end
    local u = Id64ToString(uid)
    local o = G.Opts()
    local last = o.last and G.Sets()[o.last]
    if last then
        AddCustomMenuItem(zo_strformat(GetString(SI_LIBFURY_GEAR_ADD_TO), last.name), function() G.AddPiece(last.id, bag, slot) end)
    end
    AddCustomMenuItem(GetString(SI_LIBFURY_GEAR_ADD_TO_A_SET), function() G.ShowAdd(bag, slot) end)
    local mine = {}
    for id, set in pairs(G.Sets()) do
        for _, g in ipairs(set.gear or {}) do   -- lean-ok: every set is searched for this one piece
            if g.u == u then mine[#mine + 1] = { id = id, name = set.name } end
        end
    end
    table.sort(mine, function(a, b) return zo_strlower(a.name) < zo_strlower(b.name) end)
    for _, m in ipairs(mine) do
        AddCustomMenuItem(zo_strformat(GetString(SI_LIBFURY_GEAR_REMOVE_FROM), m.name), function() G.RemovePiece(m.id, u) end)
    end
end

local function MenuListen()
    if menuDone or not MenuOn() then return end
    local lcm = rawget(_G, "LibCustomMenu")   -- optional library: only there when installed
    if not lcm then return end
    menuDone = true
    lcm:RegisterContextMenu(OnItemMenu, lcm.CATEGORY_LATE)
end

function G.MenuReady() return rawget(_G, "LibCustomMenu") ~= nil end

-- Events: only while a host is on. Off means off.
local listening, bagListening = false, false

local function OnOpenBank(_, bankBag)
    if bankBag ~= BAG_BANK and not IsHouseBankBag(bankBag) then return end
    zo_callLater(function()
        G.RememberOpenChest()
        if G.Opts().side and #G.OpenBags() > 0 then G.ShowSide("bank") end
    end, 500)
end

local function OnCloseBank()
    G.RememberClosingChest()
    G.HideSide("bank")
end

local function OnInventory(_, newState)
    if newState == SCENE_SHOWN then
        if G.Active() and G.Opts().bagSide then G.ShowSide("bag") end
    elseif newState == SCENE_HIDDEN then
        G.HideSide("bag")
    end
end

function G:HostChanged()
    local on = G.Active()
    if on ~= listening then
        listening = on
        if on then
            EVENT_MANAGER:RegisterForEvent(NAME, EVENT_OPEN_BANK, OnOpenBank)
            EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CLOSE_BANK, OnCloseBank)
        else
            EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_OPEN_BANK)
            EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CLOSE_BANK)
            G.HideSide()
        end
    end
    local bagOn = on and G.Opts().bagSide == true
    local scene = bagOn ~= bagListening and SCENE_MANAGER:GetScene("inventory")
    if scene then
        bagListening = bagOn
        if bagOn then
            scene:RegisterCallback("StateChange", OnInventory)
            if scene:IsShowing() then G.ShowSide("bag") end
        else
            scene:UnregisterCallback("StateChange", OnInventory)
            G.HideSide("bag")
        end
    end
    MenuListen()
end

-- The three switches every host shows: side window at the bank, at the inventory, right-click.
function G.SetOpt(key, on)
    G.Opts()[key] = on or nil
    G:HostChanged()
    if key == "side" then
        if on and #G.OpenBags() > 0 then
            G.ShowSide("bank")
        elseif not on then
            G.HideSide("bank")
        end
    end
end

-- Keys pressed while no addon has gear sets on do nothing.
function G.KeyPressed(n) G.Key(n) end
