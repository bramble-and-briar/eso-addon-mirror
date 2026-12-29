-- Gear sets: making and changing them, their keys, where the pieces are, the item menu, and what listens to the
-- bank and the bags. See Gear.lua.

local G = LibFury.Gear
local I = G.inner
local T, Msg, Changed, PlanOf = I.T, I.Msg, I.Changed, I.PlanOf

local NAME = "LibFury_Gear"
local KEYS = 5
local BANKERS = { 267, 6376, 8994, 9743, 11097, 12413 }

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
