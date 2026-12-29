-- LibFury: gear sets, carry kits and groups for every Fury addon, so a player can use them without
-- installing the whole Armory Toolset.

local L = LibFury
local G = { hosts = {} }
G.inner = {}   -- what the Gear files share
local I = G.inner

L.Gear = G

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
            g.sets, g.groups = ZO_DeepTableCopy(old.sets), ZO_DeepTableCopy(old.groups or {})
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
        if g.chests[account] == nil then
            g.chests[account] = type(bags) == "table" and ZO_DeepTableCopy(bags) or bags
        end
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

I.T, I.Msg, I.Changed, I.PlanOf = T, Msg, Changed, PlanOf
