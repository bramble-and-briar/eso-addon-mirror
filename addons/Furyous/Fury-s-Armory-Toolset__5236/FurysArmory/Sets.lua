-- Fury's Armory Toolset: gear sets (2026.12.15.36, Albert: "for a LOT of trials we have to mix and match
-- sets with other players ... choose new sets to wear without having to create a whole new
-- variation").
--   2026.12.18.18 (Albert: "if you make a set it is always shared in a dropdown listed by alpha so
--   you can just assign it to a variation on any toon. I reuse a LOT of the same sets"):
--   Gear sets and groups are one list for every character on this PC. Gear storage finds each
--   character's own copy of a piece (the same item, trait, quality and enchant). A set is a name
--   plus the slots you ticked: Armor, Jewelry and Monster tick their slots for you, Custom is any
--   1 to 14 slots. Variations and groups stack sets (Set 1, Set 2...); a set can't take a slot an
--   earlier set has, and only one set may hold a mythic (the game allows one). The old set
--   locations and the automatic mythic rule are gone ("we can't do all the thinking for the user").
--   Wear puts the set's pieces on and touches nothing else. It runs the same Gear step as a load,
--   so Gear storage finds pieces in your bank and puts the replaced ones back.
--   Before anything moves, a set check counts the outfit you would end up in.
local A = FurysArmory

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- A to Z
A.SET_KINDS = {
    { id = "armor",   label = GetString(SI_LIBFURY_W_ARMOR) },
    { id = "custom",  label = GetString(SI_FURYSARMORY_CUSTOM) },
    { id = "jewelry", label = GetString(SI_FURYSARMORY_JEWELRY) },
    { id = "monster", label = GetString(SI_FURYSARMORY_MONSTER) },
}
local KIND_NAME = {}
for _, k in ipairs(A.SET_KINDS) do KIND_NAME[k.id] = k.label end
KIND_NAME.kit = GetString(SI_LIBFURY_GEAR_CARRY_KIT)   -- 2026.12.22.03: made in LibFury's editor
function A.KindName(kind) return KIND_NAME[kind] or GetString(SI_FURYSARMORY_CUSTOM) end
A.LocName = A.KindName   -- older callers

-- top to bottom, as the character window shows them
A.SET_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local SLOT_NAME = {
    [EQUIP_SLOT_HEAD] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_HEAD)), [EQUIP_SLOT_SHOULDERS] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_SHOULDERS)), [EQUIP_SLOT_CHEST] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_CHEST)),
    [EQUIP_SLOT_HAND] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_HAND)), [EQUIP_SLOT_WAIST] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_WAIST)), [EQUIP_SLOT_LEGS] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_LEGS)),
    [EQUIP_SLOT_FEET] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_FEET)), [EQUIP_SLOT_NECK] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_NECK)), [EQUIP_SLOT_RING1] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_RING1)),
    [EQUIP_SLOT_RING2] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_RING2)), [EQUIP_SLOT_MAIN_HAND] = GetString(SI_FURYSARMORY_FRONT_BAR_MAIN_HAND),
    [EQUIP_SLOT_OFF_HAND] = GetString(SI_FURYSARMORY_FRONT_BAR_OFF_HAND), [EQUIP_SLOT_BACKUP_MAIN] = GetString(SI_FURYSARMORY_BACK_BAR_MAIN_HAND),
    [EQUIP_SLOT_BACKUP_OFF] = GetString(SI_FURYSARMORY_BACK_BAR_OFF_HAND),
}
function A.SlotName(e) return SLOT_NAME[e] or "?" end

-- The slots each preset ticks (Albert 2026-12-18). Jewelry may leave its back bar out.
A.KIND_SLOTS = {
    armor   = { EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST, EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET },
    jewelry = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND,
                EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF },
    monster = { EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS },
}
local JEWELRY_NO_BACK = { EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2, EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND }

-- "1,2,3": a list of slots in one order, to compare.
local function SlotKey(slots)
    local copy = {}
    for i, e in ipairs(slots or {}) do copy[i] = e end
    table.sort(copy)
    return table.concat(copy, ",")
end

-- The preset a list of ticked slots is, else "custom".
function A.KindOf(slots)
    local key = SlotKey(slots)
    for kind, list in pairs(A.KIND_SLOTS) do
        if SlotKey(list) == key then return kind end
    end
    if SlotKey(JEWELRY_NO_BACK) == key then return "jewelry" end
    return "custom"
end

-- The slots a set holds: the ones ticked, else the ones with a piece (older sets).
function A.SetSlots(set)
    if set.slots and #set.slots > 0 then return set.slots end
    local out = {}
    for _, g in ipairs(set.gear or {}) do out[#out + 1] = g.e end
    return out
end

------------------------------------------------------------------------------
-- One list for every character (2026.12.18.18)
--   sv.gearSets = { sets = { [id] = set }, nextSet, groups = { [id] = group }, nextGroup }
--   set   = { id, name, kind, slots, gear = { { e, u, link } }, tags, at }
--   group = { id, name, list = { set id, ... }, tags, at }
------------------------------------------------------------------------------
local OLD_ORDER = { "body", "jewelry", "monster", "back", "oneoff", "mythic" }

-- 2026.12.22.03: the list lives in LibFury now (LibFury.Gear), shared with Fury's Quality of Life.
-- sv.gearSets is copied there once and stays here, untouched, as a backup.
local function Store()
    return LibFury.Gear.Store(A.SV())
end

-- A name not taken yet: the character's name is added when it is.
local function FreeName(names, name, who)
    if not names[zo_strlower(name)] then return name end
    local try = name .. " (" .. (who or "?") .. ")"
    local n = 1
    while names[zo_strlower(try)] do
        n = n + 1
        try = name .. " (" .. (who or "?") .. " " .. n .. ")"
    end
    return try
end

local function CopyTags(tags)
    return { dps = tags ~= nil and tags.dps == true, heal = tags ~= nil and tags.heal == true, tank = tags ~= nil and tags.tank == true }
end

-- This character's own sets and groups (saved before 2026.12.18.18) move into the one list, once.
-- A set with the same name and slots as one already there is kept once. A preset's slots make it
-- that preset, anything else is Custom. The old lists stay under setsOld and groupsOld.
local function MoveMine(g)
    local c = A.Char()
    if c.gearMoved then return end
    c.gearMoved = true
    if not c.sets and not c.groups then return end
    local names, remap, moved = {}, {}, 0
    for _, set in pairs(g.sets) do names[zo_strlower(set.name)] = set end
    for oldId, set in pairs(c.sets or {}) do
        local slots = {}
        for i, e in ipairs(A.SetSlots(set)) do slots[i] = e end
        local same = names[zo_strlower(set.name)]
        if same and SlotKey(A.SetSlots(same)) == SlotKey(slots) then
            remap[oldId] = same.id
        else
            local id = g.nextSet
            g.nextSet = id + 1
            local name = FreeName(names, set.name, c.who)
            local gear = {}
            for i, x in ipairs(set.gear or {}) do gear[i] = { e = x.e, u = x.u, link = x.link } end
            g.sets[id] = { id = id, name = name, kind = A.KindOf(slots), slots = slots, gear = gear, at = set.at or os.time(), tags = CopyTags(set.tags) }
            names[zo_strlower(name)] = g.sets[id]
            remap[oldId] = id
            moved = moved + 1
        end
    end
    local groupNames = {}
    for _, group in pairs(g.groups) do groupNames[zo_strlower(group.name)] = true end
    for _, group in pairs(c.groups or {}) do
        local list, seen = {}, {}
        for _, loc in ipairs(OLD_ORDER) do
            local id = group.sets and remap[group.sets[loc]]
            if id and not seen[id] then
                seen[id] = true
                list[#list + 1] = id
            end
        end
        if #list > 0 then
            local id = g.nextGroup
            g.nextGroup = id + 1
            local name = FreeName(groupNames, group.name, c.who)
            groupNames[zo_strlower(name)] = true
            g.groups[id] = { id = id, name = name, list = list, at = group.at or os.time(), tags = CopyTags(group.tags) }
        end
    end
    c.setsOld, c.groupsOld = c.sets, c.groups
    c.sets, c.groups, c.nextSetId, c.nextGroupId = nil, nil, nil, nil
    c.wornSets = {}
    if moved > 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GEAR_SETS_OF_S_SETS_MOVED), moved, c.who or GetString(SI_FURYSARMORY_THIS_CHARACTER)))
    end
end

-- Every gear set, the same on every character: { [id] = set }.
function A.Sets()
    local g = Store()
    MoveMine(g)
    local c = A.Char()
    c.wornSets = c.wornSets or {}
    return g.sets
end

function A.NewSetId()
    local g = Store()
    local id = g.nextSet
    g.nextSet = id + 1
    return id
end

-- Every group: { [id] = group }.
function A.Groups()
    local g = Store()
    MoveMine(g)
    return g.groups
end

function A.NewGroupId()
    local g = Store()
    local id = g.nextGroup
    g.nextGroup = id + 1
    return id
end

------------------------------------------------------------------------------
-- Stacking sets (variations and groups): Set 1, Set 2... in order
------------------------------------------------------------------------------
function A.SetHasMythic(set)
    for _, g in ipairs(set.gear or {}) do
        if A.PieceInfo(g.link).mythic then return true end
    end
    return false
end

-- Why set id can't join the list, or nil when it can: a slot an earlier set has, or a second
-- mythic. ("Feet is used by Ansuul's Torment.")
function A.StackProblem(list, id)
    local all = A.Sets()
    local set = all[id]
    if not set then return GetString(SI_FURYSARMORY_THAT_SET_WAS_DELETED) end
    if set.kit then return zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), set.name) end
    local mine = {}
    for _, e in ipairs(A.SetSlots(set)) do mine[e] = true end
    local mythic = A.SetHasMythic(set)
    for _, otherId in ipairs(list) do
        local other = all[otherId]
        if otherId == id then return GetString(SI_FURYSARMORY_IT_IS_IN_THE_LIST_ALREADY) end
        if other then
            local clash = {}
            for _, e in ipairs(A.SET_SLOTS) do
                if mine[e] then
                    for _, x in ipairs(A.SetSlots(other)) do
                        if x == e then clash[#clash + 1] = A.SlotName(e) end
                    end
                end
            end
            if #clash > 0 then
                return zo_strformat(GetString(SI_FURYSARMORY_USED_BY), table.concat(clash, ", "), #clash == 1 and (GetString(SI_FURYSARMORY_IS)) or GetString(SI_FURYSARMORY_ARE), other.name)
            end
            if mythic and A.SetHasMythic(other) then
                return zo_strformat(GetString(SI_FURYSARMORY_ONLY_ONE_MYTHIC_HOLDS_ONE_ALREADY), other.name)
            end
        end
    end
end

-- A list of set ids without the deleted ones.
function A.LiveList(list)
    local all, out = A.Sets(), {}
    for _, id in ipairs(list or {}) do
        if all[id] then out[#out + 1] = id end
    end
    return out
end

-- The pieces of a list of sets, slot by slot ({ e, u, link, set }). A later set never shares a
-- slot with an earlier one when it was added here, but an older group might: the later one wins.
function A.StackPieces(list)
    local all, bySlot = A.Sets(), {}
    for _, id in ipairs(list or {}) do
        local set = all[id]
        -- 2026.12.22.03: a carry kit is never worn, so it never stacks
        if set and not set.kit then
            for _, g in ipairs(set.gear or {}) do bySlot[g.e] = { e = g.e, u = g.u, link = g.link, set = set } end
        end
    end
    local out = {}
    for _, e in ipairs(A.SET_SLOTS) do
        if bySlot[e] then out[#out + 1] = bySlot[e] end
    end
    return out
end

-- A variation's gear with its sets over it: the sets' pieces in their slots, the saved gear in
-- the rest. A two-handed weapon from a set empties the other hand; a mythic from a set takes the
-- saved mythic off (the game allows one).
function A.OverlaySets(gear, list)
    local pieces = A.StackPieces(list)
    if #pieces == 0 then return gear end
    local taken, setMythic = {}, false
    for _, p in ipairs(pieces) do
        taken[p.e] = true
        if A.PieceInfo(p.link).mythic then setMythic = true end
        if A.OFF_OF[p.e] and A.PieceInfo(p.link).et == EQUIP_TYPE_TWO_HAND then taken[A.OFF_OF[p.e]] = true end
    end
    local out = {}
    for _, g in ipairs(gear or {}) do
        if not taken[g.e] and not (setMythic and A.PieceInfo(g.link).mythic) then out[#out + 1] = g end
    end
    for _, p in ipairs(pieces) do out[#out + 1] = { e = p.e, u = p.u, link = p.link } end
    return out
end

-- What a variation puts on: its saved snapshot, with its gear sets over the gear. The same table
-- when it has no sets; otherwise a view of it with its own gear list (nothing saved changes).
function A.VarSnap(var)
    if not var then return nil end
    if not var.sets or #var.sets == 0 then return var.snap end
    return setmetatable({ gear = A.OverlaySets(var.snap.gear, var.sets) }, { __index = var.snap })
end

------------------------------------------------------------------------------
-- Pieces
------------------------------------------------------------------------------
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
local OFF_OF = { [EQUIP_SLOT_MAIN_HAND] = EQUIP_SLOT_OFF_HAND, [EQUIP_SLOT_BACKUP_MAIN] = EQUIP_SLOT_BACKUP_OFF }
local MAIN_OF = { [EQUIP_SLOT_OFF_HAND] = EQUIP_SLOT_MAIN_HAND, [EQUIP_SLOT_BACKUP_OFF] = EQUIP_SLOT_BACKUP_MAIN }
A.OFF_OF, A.MAIN_OF = OFF_OF, MAIN_OF

local infos = {}

-- What a piece is: { name, et, quality, trait, mythic, set, max }. set = its set's name, with
-- "Perfected" taken off so both kinds count as one set (the game counts them together).
function A.PieceInfo(link)
    local info = infos[link]
    if info then return info end
    local hasSet, setName, _, _, maxEquipped, setId = GetItemLinkSetInfo(link, false)
    local trait = GetItemLinkTraitInfo(link)
    info = { name = Clean(GetItemLinkName(link)), et = GetItemLinkEquipType(link),
             quality = GetItemLinkFunctionalQuality(link), trait = "",
             mythic = GetItemLinkDisplayQuality(link) == ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE }
    if trait ~= ITEM_TRAIT_TYPE_NONE then info.trait = Clean(GetString("SI_ITEMTRAITTYPE", trait)) end
    -- 2026.12.21.31 (Albert: "where do I see the enchantments on my gear?"): the enchant's name
    local kind = A.EnchantKind(GetItemLinkFinalEnchantId(link))
    info.enchant = kind and Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", kind)) or ""
    if hasSet then
        -- 2026.12.23.02: the plain set's own name by set id, so both kinds are one set in every
        -- game language (taking the English word "Perfected" off only worked on an English client)
        local plain = GetItemSetUnperfectedSetId(setId)
        if plain ~= 0 then setName = GetItemSetName(plain) end
        info.set = (Clean(setName):gsub("^Perfected ", ""))
        info.max = maxEquipped
        if maxEquipped == 1 then info.mythic = true end
    end
    infos[link] = info
    return info
end

function A.PieceFits(link, e)
    for _, slot in ipairs(FITS[A.PieceInfo(link).et] or {}) do
        if slot == e then return true end
    end
    return false
end

-- "Turning Tide Cuirass, Divines, Magicka" (2026.12.21.31: with the enchant)
function A.PieceText(link)
    local info = A.PieceInfo(link)
    local text = info.name
    if info.trait ~= "" then text = text .. ", " .. info.trait end
    if info.enchant ~= "" then text = text .. ", " .. info.enchant end
    return text
end

-- 2026.12.18.22 (Albert: "show when I mouse over it ... I don't know which is which"): each piece
-- of a set as "Chest: Slimecraw Jerkin (Medium), Divines", for the Gear sets tab's hover tip.
local WEIGHT_WORD = { [ARMORTYPE_LIGHT] = GetString(SI_LIBFURY_W_LIGHT), [ARMORTYPE_MEDIUM] = GetString(SI_FURYSARMORY_MEDIUM), [ARMORTYPE_HEAVY] = GetString(SI_LIBFURY_W_HEAVY) }
function A.SetPieceLines(set)
    local lines = {}
    for _, g in ipairs(set and set.gear or {}) do
        local info = A.PieceInfo(g.link)
        local weight = WEIGHT_WORD[GetItemLinkArmorType(g.link)]
        lines[#lines + 1] = A.SlotName(g.e) .. ": " .. info.name .. (weight and (" (" .. weight .. ")") or "")
            .. (info.trait ~= "" and (", " .. info.trait) or "")
            .. (info.enchant ~= "" and (", " .. info.enchant) or "")
    end
    return lines
end

local RANK = { worn = 5, bag = 4, open = 3, bank = 2, chest = 1 }

-- Every piece of gear you own that this character can reach or see: what you wear, your bag, and
-- with Gear storage on your bank and the storage chests you opened since you logged in.
-- { kind, bag, slot, link, u, where }; kind "worn" for what you have on.
function A.SetPool()
    local pool = {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            pool[#pool + 1] = { kind = "worn", bag = BAG_WORN, slot = e, link = link, where = GetString(SI_FURYSARMORY_WHERE_WORN),
                                u = Id64ToString(GetItemUniqueId(BAG_WORN, e)) }
        end
    end
    for _, it in ipairs(A.OwnedItems()) do
        if FITS[GetItemLinkEquipType(it.link)] and GetItemLinkActorCategory(it.link) ~= GAMEPLAY_ACTOR_CATEGORY_COMPANION then
            pool[#pool + 1] = it
        end
    end
    return pool
end

-- The pieces that can go in a slot, one line per kind of piece (copies count once, the nearest
-- copy named), A to Z. filter: part of a piece's or a set's name, lower case.
-- used (2026.12.15.40, Albert: "the item I picked for the front bar was on the list" of the back
-- bar): { [item id] = true }, the copies picked for the set's other slots. They are left out, so
-- a piece shows again only when you own another copy of it.
function A.PieceChoices(pool, e, filter, used)
    local best, out = {}, {}
    for _, it in ipairs(pool) do
        if not (used and used[it.u]) and A.PieceFits(it.link, e) then
            local info = A.PieceInfo(it.link)
            local words = zo_strlower(info.name .. " " .. (info.set or "") .. " " .. info.trait)
            if not filter or filter == "" or zo_plainstrfind(words, filter) then
                local sig = A.ItemSig(it.link)
                local have = best[sig]
                if not have then
                    best[sig] = it
                    out[#out + 1] = sig
                elseif RANK[it.kind] > RANK[have.kind] then
                    best[sig] = it
                end
            end
        end
    end
    local list = {}
    for _, sig in ipairs(out) do list[#list + 1] = best[sig] end
    table.sort(list, function(a, b)
        local ta, tb = zo_strlower(A.PieceText(a.link)), zo_strlower(A.PieceText(b.link))
        if ta ~= tb then return ta < tb end
        return A.PieceInfo(a.link).quality > A.PieceInfo(b.link).quality
    end)
    return list
end

-- 2026.12.15.53/.18.18 (Albert: "it should pick the slot based on the name I search for"): the
-- slots the pieces with that in their name fit, whether any was found, and whether every one of
-- them is a mythic.
function A.PieceSlotsFor(pool, filter)
    local slots, any, allMythic = {}, false, true
    for _, it in ipairs(pool) do
        local info = A.PieceInfo(it.link)
        if zo_plainstrfind(zo_strlower(info.name .. " " .. (info.set or "") .. " " .. info.trait), filter) then
            any = true
            if not info.mythic then allMythic = false end
            for _, e in ipairs(FITS[info.et] or {}) do slots[e] = true end
        end
    end
    return slots, any, any and allMythic
end

-- Auto-fill: the best piece of a set you own for a slot. A worn one first, then your bag, then
-- the bank; the better quality among equals. used = { [item id] = true }: copies already picked.
function A.SetPieceFor(pool, set, e, used)
    local pick
    for _, it in ipairs(pool) do
        if not used[it.u] and A.PieceFits(it.link, e) then
            local info = A.PieceInfo(it.link)
            if info.set == set then
                if not pick or RANK[it.kind] > RANK[pick.kind]
                   or (RANK[it.kind] == RANK[pick.kind] and info.quality > A.PieceInfo(pick.link).quality) then
                    pick = it
                end
            end
        end
    end
    return pick
end

------------------------------------------------------------------------------
-- The set check (the same rules as the gear check you know): body and jewelry always count, of
-- the two bars the better one, a two-handed weapon counts twice.
------------------------------------------------------------------------------
local FRONT = { [EQUIP_SLOT_MAIN_HAND] = true, [EQUIP_SLOT_OFF_HAND] = true }
local BACK = { [EQUIP_SLOT_BACKUP_MAIN] = true, [EQUIP_SLOT_BACKUP_OFF] = true }

-- outfit = { [equip slot] = { link, u } }. Gives { [set] = { best, max } } and the mythic's slot.
local function Count(outfit)
    local base, front, back, max, mythicAt = {}, {}, {}, {}, nil
    for e, piece in pairs(outfit) do
        local info = A.PieceInfo(piece.link)
        if info.mythic then mythicAt = e end
        if info.set and not info.mythic then
            max[info.set] = info.max
            local n = info.et == EQUIP_TYPE_TWO_HAND and 2 or 1
            local into = FRONT[e] and front or (BACK[e] and back or base)
            into[info.set] = (into[info.set] or 0) + n
        end
    end
    local sets = {}
    for set, m in pairs(max) do
        sets[set] = { best = (base[set] or 0) + zo_max(front[set] or 0, back[set] or 0), max = m }
    end
    return sets, mythicAt
end

-- What the set check has to say about an outfit: a list of lines, empty when all is well.
function A.SetFindings(outfit)
    local sets, mythicAt = Count(outfit)
    local lines, shortByOne = {}, 0
    for set, s in pairs(sets) do
        if s.best > s.max then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_PIECES_THE_SET_ONLY_COUNTS), set, s.best, s.max)
        elseif s.best < s.max and ((s.max >= 3 and s.best >= 2) or s.max == 2) then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_OF_2), set, s.best, s.max)
            if s.best == s.max - 1 then shortByOne = shortByOne + 1 end
        end
    end
    table.sort(lines)
    -- a mythic takes a slot, so one set one piece short is how it should be
    if mythicAt and #lines == 1 and shortByOne == 1 then return {} end
    return lines
end

------------------------------------------------------------------------------
-- Wearing
------------------------------------------------------------------------------
local function WornOutfit()
    local outfit = {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then outfit[e] = { link = link, u = Id64ToString(GetItemUniqueId(BAG_WORN, e)) } end
    end
    return outfit
end

local function SamePiece(a, b)
    return a ~= nil and b ~= nil and (a.u == b.u or A.ItemSig(a.link) == A.ItemSig(b.link))
end

-- The piece a slot goes back to when a mythic leaves it: from the gear set you put on last for
-- that location, else from the saved set with the most pieces on you right now.
local function RestoreFor(e, outfit)
    local c = A.Char()
    local bestPiece, bestScore = nil, 0
    for id, set in pairs(A.Sets()) do
        local piece, on = nil, 0
        for _, g in ipairs(set.gear or {}) do
            if g.e == e then
                if not A.PieceInfo(g.link).mythic then piece = g end
            elseif SamePiece(outfit[g.e], g) then
                on = on + 1
            end
        end
        if piece then
            local score = on + (c.wornSets[set.kind] == id and 100 or 0)
            if score > bestScore then bestPiece, bestScore = piece, score end
        end
    end
    return bestPiece
end

-- Puts the outfit's changes on: set check first, then the Gear step.
--   gear     the pieces to put on ({ e, u, link }), in order
--   outfit   what you would wear afterwards
--   notes    lines for chat
--   onGo()   runs once it is decided (not on Cancel)
local function Go(name, gear, outfit, notes, onGo)
    local worn = WornOutfit()
    local list, mythics, back = {}, {}, {}
    for _, g in ipairs(gear) do
        if not SamePiece(worn[g.e], g) then
            -- 2026.12.15.47: only a piece of a saved gear set or variation may go back into the bank;
            -- anything else you had on stays in your bag
            if worn[g.e] and A.InSaved(worn[g.e].u, worn[g.e].link) then back[worn[g.e].u] = worn[g.e].link end
            -- the game allows one mythic, so a mythic goes on last, after the old one came off
            if A.PieceInfo(g.link).mythic then mythics[#mythics + 1] = g else list[#list + 1] = g end
        end
    end
    for _, g in ipairs(mythics) do list[#list + 1] = g end
    local function Run()
        if onGo then onGo() end
        if #notes > 0 then A.Msg(table.concat(notes, " ")) end
        if #list == 0 then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_IS_ALREADY_ON_2), tostring(name)))
            A.RefreshSets()
            return
        end
        A.WearGear(list, name, back)
    end
    local findings = A.SetFindings(outfit)
    if #findings == 0 then Run() return end
    local text = zo_strformat(GetString(SI_FURYSARMORY_WITH_ON_YOU_WOULD_WEAR_NOTHING_HAS), tostring(name), table.concat(findings, "\n"))
    if #notes > 0 then text = text .. "\n\n" .. table.concat(notes, "\n") end
    A.Theme.Confirm(GetString(SI_FURYSARMORY_SET_CHECK), text, GetString(SI_FURYSARMORY_PUT_IT_ON_ANYWAY), Run)
end

-- pieces = { { e, u, link } }: a gear set's pieces, or one mythic.
local function Wear(name, pieces, onGo)
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    local outfit = WornOutfit()
    local notes, gear = {}, {}
    local oldAt, newMythic
    for e, piece in pairs(outfit) do
        if A.PieceInfo(piece.link).mythic then oldAt = e end
    end
    for _, g in ipairs(pieces) do
        if A.PieceInfo(g.link).mythic then newMythic = g end
    end
    if newMythic and oldAt and oldAt ~= newMythic.e and not SamePiece(outfit[oldAt], newMythic) then
        -- the game allows one mythic: the old one's slot gets its set piece back
        local restore = RestoreFor(oldAt, outfit)
        if not restore then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_YOU_WEAR_AND_THE_GAME_ALLOWS),
                A.PieceInfo(outfit[oldAt].link).name, A.SlotName(oldAt)))
            return
        end
        notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_COMES_OFF_ONE_MYTHIC_AT_A), A.PieceInfo(outfit[oldAt].link).name, A.PieceInfo(restore.link).name)
        outfit[oldAt] = { link = restore.link, u = restore.u }
        gear[#gear + 1] = restore
        oldAt = nil
    end
    for _, g in ipairs(pieces) do
        if not newMythic and g.e == oldAt then
            notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_YOUR_MYTHIC_STAYS_ON_SO_IS), A.SlotName(g.e), A.PieceInfo(g.link).name)
        else
            outfit[g.e] = { link = g.link, u = g.u }
            gear[#gear + 1] = g
            -- a two-handed weapon empties the other hand
            if OFF_OF[g.e] and A.PieceInfo(g.link).et == EQUIP_TYPE_TWO_HAND then outfit[OFF_OF[g.e]] = nil end
        end
    end
    Go(name, gear, outfit, notes, onGo)
end

function A.WearSet(id)
    local set = A.Sets()[id]
    if not set then return end
    if set.kit then A.Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), set.name)) return end
    if #(set.gear or {}) == 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_HAS_NO_PIECES_YET_PRESS_EDIT_AND), tostring(set.name))) return end
    Wear(set.name, set.gear, function() A.Char().wornSets[set.kind] = id end)
end

-- The mythics you own, one line per kind, A to Z.
function A.Mythics()
    local pool = A.SetPool()
    local seen, list = {}, {}
    for _, it in ipairs(pool) do
        if A.PieceInfo(it.link).mythic then
            local sig = A.ItemSig(it.link)
            if not seen[sig] then
                seen[sig] = it
                list[#list + 1] = sig
            elseif RANK[it.kind] > RANK[seen[sig].kind] then
                seen[sig] = it
            end
        end
    end
    local out = {}
    for _, sig in ipairs(list) do out[#out + 1] = seen[sig] end
    table.sort(out, function(a, b) return A.PieceInfo(a.link).name < A.PieceInfo(b.link).name end)
    return out
end

function A.WornMythic()
    for e, piece in pairs(WornOutfit()) do
        if A.PieceInfo(piece.link).mythic then return e, piece end
    end
end

-- Puts a mythic on, in its own slot (a ring: where a mythic ring is now, else Ring 2).
function A.WearMythic(it)
    local slots = FITS[A.PieceInfo(it.link).et]
    if not slots then return end
    local e = slots[1]
    if #slots > 1 then
        e = slots[2]
        local at = A.WornMythic()
        for _, slot in ipairs(slots) do
            if slot == at then e = slot end
        end
    end
    Wear(A.PieceInfo(it.link).name, { { e = e, u = it.u, link = it.link } })
end

-- Mythic > None: the mythic's slot gets its set piece back, and so do your shoulders and head
-- when the mythic rule put a 5-piece set's piece there.
function A.MythicOff()
    if A.IsLoading() then A.Msg(GetString(SI_FURYSARMORY_STILL_LOADING_TRY_AGAIN_IN_A)) return end
    local outfit = WornOutfit()
    local at
    for e, piece in pairs(outfit) do
        if A.PieceInfo(piece.link).mythic then at = e end
    end
    if not at then A.Msg(GetString(SI_FURYSARMORY_YOU_HAVE_NO_MYTHIC_ON)) return end
    local name = A.PieceInfo(outfit[at].link).name
    local restore = RestoreFor(at, outfit)
    if not restore then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_NO_GEAR_SET_OF_YOURS_HAS), A.SlotName(at)))
        return
    end
    local gear, notes = { restore }, {}
    outfit[at] = { link = restore.link, u = restore.u }
    for _, e in ipairs({ EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_HEAD }) do
        if e ~= at then
            local piece = RestoreFor(e, outfit)
            local there = outfit[e] and A.PieceInfo(outfit[e].link)
            -- only where a bigger set's piece sits in a monster slot now
            if piece and there and there.set and there.max >= 3 and not SamePiece(outfit[e], piece) and A.PieceInfo(piece.link).set ~= there.set then
                outfit[e] = { link = piece.link, u = piece.u }
                gear[#gear + 1] = piece
                notes[#notes + 1] = zo_strformat(GetString(SI_FURYSARMORY_GOES_BACK_ON_YOUR), A.PieceInfo(piece.link).name, A.SlotName(e))
            end
        end
    end
    Go(zo_strformat(GetString(SI_FURYSARMORY_OFF_3), tostring(name)), gear, outfit, notes)
end

------------------------------------------------------------------------------
-- For the page
------------------------------------------------------------------------------
-- Where a set's pieces are, in a few words, and whether all of it is on.
-- items: what A.OwnedItems() gave (read once for the whole list).
function A.SetWhere(set, items)
    if #(set.gear or {}) == 0 then return GetString(SI_FURYSARMORY_NO_PIECES_YET), false end
    local seen, order, on = {}, {}, true
    local function Add(text)
        if not seen[text] then
            seen[text] = 0
            order[#order + 1] = text
        end
        seen[text] = seen[text] + 1
    end
    for _, p in ipairs(A.GearPlan({ gear = set.gear }, items)) do
        if p.src == "worn" and not p.near then
            Add(GetString(SI_FURYSARMORY_ON))
        else
            on = false
            if p.src == "worn" then Add(GetString(SI_FURYSARMORY_NEAR_MATCH_ON))
            elseif p.src == "later" then Add(GetString(SI_FURYSARMORY_WORN_OTHER_SLOT))
            elseif p.src == "bag" then Add(GetString(SI_FURYSARMORY_BAG))
            elseif p.src == "missing" then Add(GetString(SI_FURYSARMORY_NOT_FOUND))
            else Add("|c" .. A.Theme.HEX.WARN .. p.item.where .. "|r") end
        end
    end
    if on then return GetString(SI_FURYSARMORY_ON_NOW), true end
    local parts = {}
    for _, text in ipairs(order) do
        parts[#parts + 1] = #order > 1 and (seen[text] .. " " .. text) or text
    end
    return table.concat(parts, ", "), false
end

function A.TagText(set)
    local tags = {}
    if set.tags and set.tags.dps then tags[#tags + 1] = "DPS" end
    if set.tags and set.tags.heal then tags[#tags + 1] = GetString(SI_FURYSARMORY_HEAL) end
    if set.tags and set.tags.tank then tags[#tags + 1] = GetString(SI_LIBFURY_W_TANK) end
    if #tags == 0 then return "none" end
    return table.concat(tags, ", ")
end

-- The side panel's text for a set.
function A.SetText(set)
    local lines = { set.name, "", zo_strformat(GetString(SI_FURYSARMORY_TYPE_3), tostring(A.KindName(set.kind))), zo_strformat(GetString(SI_FURYSARMORY_TAGS_3), tostring(A.TagText(set))), "", GetString(SI_FURYSARMORY_PIECES_2) }
    local where = A.GearWhere({ gear = set.gear or {} })
    local have = {}
    for _, g in ipairs(set.gear or {}) do have[g.e] = g end
    for _, e in ipairs(A.SetSlots(set)) do
        local g = have[e]
        if g then
            lines[#lines + 1] = "   " .. A.SlotName(e) .. ": " .. A.PieceText(g.link) .. (where[e] and ("  " .. where[e]) or "")
        else
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_EMPTY_5), tostring(A.SlotName(e)))
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = GetString(SI_FURYSARMORY_WEAR_PUTS_THESE_PIECES_ON_AND)
    if not A.StorageOn() then
        lines[#lines + 1] = ""
        lines[#lines + 1] = GetString(SI_FURYSARMORY_PIECES_ARE_LOOKED_FOR_ON_YOU)
    end
    return table.concat(lines, "\n")
end

------------------------------------------------------------------------------
-- Groups (2026.12.15.41, Albert: "Groups so I can group sets together for a one click option")
--   2026.12.18.18: a group is a name, tags and a list of gear sets (Set 1, Set 2...), stacked by
--   the same rules as a variation's sets. It points at the sets, it does not copy them: change a
--   set and every group that holds it follows.
------------------------------------------------------------------------------
-- The pieces of a group's sets, and the sets of it that were deleted (their names are gone, so
-- the count only).
function A.GroupPieces(group)
    local live = A.LiveList(group.list)
    return A.StackPieces(live), #(group.list or {}) - #live
end

function A.WearGroup(id)
    local group = A.Groups()[id]
    if not group then return end
    if group.carry then A.Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), group.name)) return end
    local pieces, gone = A.GroupPieces(group)
    if #pieces == 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_HAS_NO_SETS_WITH_PIECES_PRESS_EDIT), tostring(group.name))) return end
    if gone > 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_OF_ITS_SETS_DELETED_SO_THOSE), group.name, gone, gone == 1 and (GetString(SI_FURYSARMORY_WAS)) or GetString(SI_FURYSARMORY_WERE)))
    end
    local gear = {}
    for i, p in ipairs(pieces) do gear[i] = { e = p.e, u = p.u, link = p.link } end
    Wear(group.name, gear, function()
        local worn = A.Char().wornSets
        for _, setId in ipairs(A.LiveList(group.list)) do worn[A.Sets()[setId].kind] = setId end
    end)
end

-- Where a group's pieces are, in a few words, and whether all of it is on.
function A.GroupWhere(group, items)
    local pieces = A.GroupPieces(group)
    return A.SetWhere({ gear = pieces }, items)
end

-- The names of a group's sets, in the editor's order.
-- 2026.12.15.49: a short form of a set's name for a group's name. Several words: their first
-- letters ("Lucent Echoes" = LE, small words stay small: "Claw of Yolnahkriin" = CoY). One word:
-- its first six letters ("Tremorscale" = Tremor).
local SMALL = { of = true, the = true, ["and"] = true, a = true, an = true, ["in"] = true, to = true }
function A.Abbrev(name)
    local words = {}
    for word in string.gmatch(name, "[^%s%-]+") do words[#words + 1] = word end
    if #words == 0 then return "" end
    if #words == 1 then return string.sub(words[1], 1, 6) end
    local out = {}
    for _, word in ipairs(words) do
        local first = string.match(word, "^[%z\1-\127\194-\244][\128-\191]*") or ""
        out[#out + 1] = SMALL[zo_strlower(word)] and zo_strlower(first) or zo_strupper(first)
    end
    return table.concat(out)
end

-- The game set most pieces of a gear set belong to (its own name when none does).
function A.SetMainName(set)
    local count, best, bestCount = {}, nil, 0
    for _, g in ipairs(set.gear or {}) do
        local name = A.PieceInfo(g.link).set
        if name then
            count[name] = (count[name] or 0) + 1
            if count[name] > bestCount then best, bestCount = name, count[name] end
        end
    end
    return best or set.name
end

-- A name for a group from its sets, in order: "LE / PW / Tremor".
function A.GroupAutoName(list)
    local parts, seen = {}, {}
    for _, id in ipairs(list or {}) do
        local set = A.Sets()[id]
        if set then
            local short = A.Abbrev(A.SetMainName(set))
            if short ~= "" and not seen[short] then
                seen[short] = true
                parts[#parts + 1] = short
            end
        end
    end
    return table.concat(parts, " / ")
end

function A.GroupSetNames(group)
    local all, names = A.Sets(), {}
    for _, id in ipairs(group.list or {}) do
        names[#names + 1] = all[id] and all[id].name or GetString(SI_FURYSARMORY_SET_DELETED)
    end
    return names
end

-- 2026.12.18.18 (Albert: "make the sets from the gear they are wearing, so the addon will find
-- the sets and make a set for each of them (if they don't already exist) and assign it to the
-- build"): the worn pieces, grouped by the game set they belong to (Perfected and plain count as
-- one, a mythic is a set of its own). A saved set with the same slots and the same pieces is used;
-- any other gets made, named after its game set. Pieces of no set are left out.
-- Gives the list of set ids (most pieces first), how many were made and how many were found.
-- 2026.12.18.20 (Albert: "assign the gear the role they are currently in"): the DPS, Heal or
-- Tank tag of the group finder role you have picked now, for sets and groups From what I wear makes.
local ROLE_TAG = { [LFG_ROLE_DPS] = "dps", [LFG_ROLE_HEAL] = "heal", [LFG_ROLE_TANK] = "tank" }
function A.RoleTags()
    local key = ROLE_TAG[GetSelectedLFGRole()]
    return key and { [key] = true } or {}
end

-- 2026.12.18.21 (Albert: "Slimecraw Med Dev and Slimecraw Lgt Sturdy would solve this issue"):
-- From what I wear names a set by its set, armor weight and trait, so two copies of one set
-- in other weights or traits don't end up as "Slimecraw" and "Slimecraw custom".
local WEIGHT_SHORT = { [ARMORTYPE_LIGHT] = GetString(SI_FURYSARMORY_LGT), [ARMORTYPE_MEDIUM] = GetString(SI_FURYSARMORY_MED), [ARMORTYPE_HEAVY] = GetString(SI_FURYSARMORY_HVY) }
-- 2026.12.19.33 (German review): looked up by trait type, so every language gets its short name
local TRAIT_SHORT = {
    [ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY] = GetString(SI_FURYSARMORY_BLOOD), [ITEM_TRAIT_TYPE_WEAPON_CHARGED] = GetString(SI_FURYSARMORY_CHARGED),
    [ITEM_TRAIT_TYPE_WEAPON_DECISIVE] = GetString(SI_FURYSARMORY_DEC), [ITEM_TRAIT_TYPE_WEAPON_DEFENDING] = GetString(SI_FURYSARMORY_DEF),
    [ITEM_TRAIT_TYPE_ARMOR_DIVINES] = GetString(SI_FURYSARMORY_DIV), [ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE] = GetString(SI_FURYSARMORY_IMPEN),
    [ITEM_TRAIT_TYPE_ARMOR_INFUSED] = GetString(SI_FURYSARMORY_INF), [ITEM_TRAIT_TYPE_WEAPON_INFUSED] = GetString(SI_FURYSARMORY_INF),
    [ITEM_TRAIT_TYPE_JEWELRY_INFUSED] = GetString(SI_FURYSARMORY_INF), [ITEM_TRAIT_TYPE_ARMOR_INTRICATE] = GetString(SI_FURYSARMORY_INTR),
    [ITEM_TRAIT_TYPE_WEAPON_INTRICATE] = GetString(SI_FURYSARMORY_INTR), [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE] = GetString(SI_FURYSARMORY_INTR),
    [ITEM_TRAIT_TYPE_ARMOR_PROSPEROUS] = GetString(SI_FURYSARMORY_INVIG), [ITEM_TRAIT_TYPE_ARMOR_NIRNHONED] = GetString(SI_FURYSARMORY_NIRN),
    [ITEM_TRAIT_TYPE_WEAPON_NIRNHONED] = GetString(SI_FURYSARMORY_NIRN), [ITEM_TRAIT_TYPE_ARMOR_ORNATE] = GetString(SI_FURYSARMORY_ORN),
    [ITEM_TRAIT_TYPE_WEAPON_ORNATE] = GetString(SI_FURYSARMORY_ORN), [ITEM_TRAIT_TYPE_JEWELRY_ORNATE] = GetString(SI_FURYSARMORY_ORN),
    [ITEM_TRAIT_TYPE_WEAPON_POWERED] = GetString(SI_FURYSARMORY_POW), [ITEM_TRAIT_TYPE_WEAPON_PRECISE] = GetString(SI_FURYSARMORY_PREC),
    [ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE] = GetString(SI_FURYSARMORY_PROT), [ITEM_TRAIT_TYPE_ARMOR_REINFORCED] = GetString(SI_FURYSARMORY_REINF),
    [ITEM_TRAIT_TYPE_WEAPON_SHARPENED] = GetString(SI_FURYSARMORY_SHARP), [ITEM_TRAIT_TYPE_ARMOR_TRAINING] = GetString(SI_FURYSARMORY_TRAIN),
    [ITEM_TRAIT_TYPE_WEAPON_TRAINING] = GetString(SI_FURYSARMORY_TRAIN), [ITEM_TRAIT_TYPE_ARMOR_WELL_FITTED] = GetString(SI_FURYSARMORY_WF),
}
local function Most(counts)
    local best, n = nil, 0
    for key, count in pairs(counts) do
        if count > n or (count == n and key < best) then best, n = key, count end
    end
    return best
end
local function WornSetName(name, gear)
    local weights, traits = {}, {}
    for _, g in ipairs(gear) do
        local w = WEIGHT_SHORT[GetItemLinkArmorType(g.link)]
        if w then weights[w] = (weights[w] or 0) + 1 end
        local t = A.PieceInfo(g.link).trait
        if t ~= "" then
            t = TRAIT_SHORT[GetItemLinkTraitInfo(g.link)] or t
            traits[t] = (traits[t] or 0) + 1
        end
    end
    local parts = { name }
    parts[#parts + 1] = Most(weights)
    parts[#parts + 1] = Most(traits)
    return table.concat(parts, " ")
end

function A.SetsFromWorn()
    local all = A.Sets()
    local bySet, order = {}, {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        if link ~= "" then
            local name = A.PieceInfo(link).set
            if name then
                if not bySet[name] then
                    bySet[name] = { name = name, slots = {}, gear = {} }
                    order[#order + 1] = name
                end
                local b = bySet[name]
                b.slots[#b.slots + 1] = e
                b.gear[#b.gear + 1] = { e = e, u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link = link }
            end
        end
    end
    table.sort(order, function(a, b)
        if #bySet[a].gear ~= #bySet[b].gear then return #bySet[a].gear > #bySet[b].gear end
        return a < b
    end)
    local names = {}
    for _, set in pairs(all) do names[zo_strlower(set.name)] = true end
    local list, made, found = {}, 0, 0
    for _, name in ipairs(order) do
        local b = bySet[name]
        local key, have = SlotKey(b.slots), nil
        for id, set in pairs(all) do
            if not have and SlotKey(A.SetSlots(set)) == key and #(set.gear or {}) == #b.gear then
                local same = true
                local mine = {}
                for _, g in ipairs(set.gear) do mine[g.e] = g end
                for _, g in ipairs(b.gear) do
                    local s = mine[g.e]
                    if not s or (s.u ~= g.u and A.ItemSig(s.link) ~= A.ItemSig(g.link)) then same = false end
                end
                if same then have = id end
            end
        end
        if have then
            found = found + 1
        else
            have = A.NewSetId()
            local kind = A.KindOf(b.slots)
            local setName = WornSetName(name, b.gear)
            local try, n = setName, 1
            while names[zo_strlower(try)] do
                n = n + 1
                try = setName .. " " .. n
            end
            names[zo_strlower(try)] = true
            all[have] = { id = have, name = try, kind = kind, slots = b.slots, gear = b.gear, at = os.time(), tags = A.RoleTags() }
            made = made + 1
        end
        list[#list + 1] = have
    end
    return list, made, found
end

-- 2026.12.18.19 (Albert: "a button to create sets from worn gear and make a group with all the
-- sets ... I don't want people to miss it"): the sets you have on, made where missing, as one
-- group. A group with the same sets in the same order is used again. Returns its id, or nil.
function A.GroupFromWorn()
    local list, made, found = A.SetsFromWorn()
    if #list == 0 then
        A.Msg(GetString(SI_FURYSARMORY_NO_SET_PIECES_ON_YOU_NOTHING))
        return nil
    end
    local groups = A.Groups()
    local key = table.concat(list, ",")
    for id, group in pairs(groups) do
        if table.concat(group.list or {}, ",") == key then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR_NEW_SET), made, found, group.name))
            return id
        end
    end
    local id = A.NewGroupId()
    local base = A.GroupAutoName(list)
    if base == "" then base = zo_strformat(GetString(SI_FURYSARMORY_GROUP), id) end
    local taken = {}
    for _, group in pairs(groups) do taken[zo_strlower(group.name)] = true end
    local name, n = base, 1
    while taken[zo_strlower(name)] do
        n = n + 1
        name = base .. " " .. n
    end
    groups[id] = { id = id, name = name, list = list, at = os.time(), tags = A.RoleTags() }
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_FROM_WHAT_I_WEAR_NEW_SET_2), made, found, name))
    return id
end

-- The side panel's text for a group.
function A.GroupText(group)
    local all = A.Sets()
    local where = A.GearWhere({ gear = A.GroupPieces(group) })
    local lines = { group.name, "", zo_strformat(GetString(SI_FURYSARMORY_TAGS_3), tostring(A.TagText(group))) }
    for i, id in ipairs(group.list or {}) do
        local set = all[id]
        lines[#lines + 1] = ""
        if set then
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SET_2), i, set.name, A.KindName(set.kind))
            for _, g in ipairs(set.gear or {}) do
                lines[#lines + 1] = "   " .. A.SlotName(g.e) .. ": " .. A.PieceText(g.link) .. (where[g.e] and ("  " .. where[g.e]) or "")
            end
        else
            lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_SET_SET_DELETED_2), i)
        end
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = GetString(SI_FURYSARMORY_WEAR_PUTS_EVERY_SET_OF_THE)
    return table.concat(lines, "\n")
end
