-- Gear sets: one piece (what it is, which slot it fits) and the pieces you own to pick from. See Sets.lua.

local A = FurysArmory
local I = A.setsInner

local function Clean(text) return zo_strformat("<<1>>", text or "") end

-- Pieces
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
    -- The enchant's name
    local kind = A.EnchantKind(GetItemLinkFinalEnchantId(link))
    info.enchant = kind and Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", kind)) or ""
    if hasSet then
        -- The plain set's own name by set id, so both kinds are one set in every game language (taking
        -- the English word "Perfected" off only worked on an English client)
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

-- "Turning Tide Cuirass, Divines, Magicka" (with the enchant)
function A.PieceText(link)
    local info = A.PieceInfo(link)
    local text = info.name
    if info.trait ~= "" then text = text .. ", " .. info.trait end
    if info.enchant ~= "" then text = text .. ", " .. info.enchant end
    return text
end

-- Each piece of a set as "Chest: Slimecraw Jerkin (Medium), Divines", for the Gear sets tab's hover
-- tip.
local WEIGHT_WORD = { [ARMORTYPE_LIGHT] = GetString(SI_LIBFURY_W_LIGHT), [ARMORTYPE_MEDIUM] = GetString(SI_FURYSARMORY_MEDIUM),
    [ARMORTYPE_HEAVY] = GetString(SI_LIBFURY_W_HEAVY) }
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

-- The pieces that can go in a slot, one line per kind of piece (copies count once, the nearest copy
-- named), A to Z. filter: part of a piece's or a set's name, lower case. used: { [item id] = true },
-- the copies picked for the set's other slots.
function A.PieceChoices(pool, e, filter, used)
    local best, out = {}, {}
    for _, it in ipairs(pool) do
        local info = not (used and used[it.u]) and A.PieceFits(it.link, e) and A.PieceInfo(it.link)
        local words = info and zo_strlower(info.name .. " " .. (info.set or "") .. " " .. info.trait)
        if words and (not filter or filter == "" or zo_plainstrfind(words, filter)) then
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
    local list = {}
    for _, sig in ipairs(out) do list[#list + 1] = best[sig] end
    table.sort(list, function(a, b)
        local ta, tb = zo_strlower(A.PieceText(a.link)), zo_strlower(A.PieceText(b.link))
        if ta ~= tb then return ta < tb end
        return A.PieceInfo(a.link).quality > A.PieceInfo(b.link).quality
    end)
    return list
end

-- The slots the pieces with that in their name fit, whether any was found, and whether every one of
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
        local info = not used[it.u] and A.PieceFits(it.link, e) and A.PieceInfo(it.link)
        if info and info.set == set then
            if not pick or RANK[it.kind] > RANK[pick.kind]
               or (RANK[it.kind] == RANK[pick.kind] and info.quality > A.PieceInfo(pick.link).quality) then
                pick = it
            end
        end
    end
    return pick
end

I.FITS, I.OFF_OF, I.RANK = FITS, OFF_OF, RANK
