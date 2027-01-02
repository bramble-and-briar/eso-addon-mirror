-- Gear sets: where a set or a group is, putting a group on, texts and short names, and sets and groups made from what
-- you wear. See Sets.lua.

local A = FurysArmory
local I = A.setsInner
local SlotKey, Wear = I.SlotKey, I.Wear

-- For the page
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
    local lines = { set.name, "", zo_strformat(GetString(SI_FURYSARMORY_TYPE_3), tostring(A.KindName(set.kind))),
        zo_strformat(GetString(SI_FURYSARMORY_TAGS_3), tostring(A.TagText(set))), "", GetString(SI_FURYSARMORY_PIECES_2) }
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

-- Groups: a group is a name, tags and a list of gear sets. It points at the sets, it does not copy
-- them. This returns the pieces of a group's sets, and how many of its sets were deleted.
function A.GroupPieces(group)
    local live = A.LiveList(group.list)
    return A.StackPieces(live), #(group.list or {}) - #live
end

function A.WearGroup(id)
    local group = A.Groups()[id]
    if not group then return end
    if group.carry then
        A.Msg(zo_strformat(GetString(SI_LIBFURY_GEAR_CARRIED_NOT_WORN), group.name))
        return
    end
    local pieces, gone = A.GroupPieces(group)
    if #pieces == 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_HAS_NO_SETS_WITH_PIECES_PRESS_EDIT), tostring(group.name)))
        return
    end
    if gone > 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_OF_ITS_SETS_DELETED_SO_THOSE), group.name, gone, gone == 1
            and (GetString(SI_FURYSARMORY_WAS)) or GetString(SI_FURYSARMORY_WERE)))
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

-- The names of a group's sets, in the editor's order. A short form of a set's name for a group's name.
-- Several words: their first letters ("Lucent Echoes" = LE, small words stay small: "Claw of
-- Yolnahkriin" = CoY).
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

-- The worn pieces, grouped by the game set they belong to (Perfected and plain count as one, a mythic
-- is a set of its own). A saved set with the same slots and the same pieces is used; any other gets
-- made, named after its game set. Pieces of no set are left out.
local ROLE_TAG = { [LFG_ROLE_DPS] = "dps", [LFG_ROLE_HEAL] = "heal", [LFG_ROLE_TANK] = "tank" }
function A.RoleTags()
    local key = ROLE_TAG[GetSelectedLFGRole()]
    return key and { [key] = true } or {}
end

-- From what I wear names a set by its set, armor weight and trait, so two copies of one set in other
-- weights or traits don't end up as "Slimecraw" and "Slimecraw custom".
local WEIGHT_SHORT = { [ARMORTYPE_LIGHT] = GetString(SI_FURYSARMORY_LGT), [ARMORTYPE_MEDIUM] = GetString(SI_FURYSARMORY_MED),
    [ARMORTYPE_HEAVY] = GetString(SI_FURYSARMORY_HVY) }
-- Looked up by trait type, so every language gets its short name
local TRAIT_SHORT = {
    [ITEM_TRAIT_TYPE_JEWELRY_BLOODTHIRSTY] = GetString(SI_FURYSARMORY_BLOOD),
        [ITEM_TRAIT_TYPE_WEAPON_CHARGED] = GetString(SI_FURYSARMORY_CHARGED),
    [ITEM_TRAIT_TYPE_WEAPON_DECISIVE] = GetString(SI_FURYSARMORY_DEC), [ITEM_TRAIT_TYPE_WEAPON_DEFENDING] = GetString(SI_FURYSARMORY_DEF),
    [ITEM_TRAIT_TYPE_ARMOR_DIVINES] = GetString(SI_FURYSARMORY_DIV), [ITEM_TRAIT_TYPE_ARMOR_IMPENETRABLE] = GetString(SI_FURYSARMORY_IMPEN),
    [ITEM_TRAIT_TYPE_ARMOR_INFUSED] = GetString(SI_FURYSARMORY_INF), [ITEM_TRAIT_TYPE_WEAPON_INFUSED] = GetString(SI_FURYSARMORY_INF),
    [ITEM_TRAIT_TYPE_JEWELRY_INFUSED] = GetString(SI_FURYSARMORY_INF), [ITEM_TRAIT_TYPE_ARMOR_INTRICATE] = GetString(SI_FURYSARMORY_INTR),
    [ITEM_TRAIT_TYPE_WEAPON_INTRICATE] = GetString(SI_FURYSARMORY_INTR),
        [ITEM_TRAIT_TYPE_JEWELRY_INTRICATE] = GetString(SI_FURYSARMORY_INTR),
    [ITEM_TRAIT_TYPE_ARMOR_PROSPEROUS] = GetString(SI_FURYSARMORY_INVIG),
        [ITEM_TRAIT_TYPE_ARMOR_NIRNHONED] = GetString(SI_FURYSARMORY_NIRN),
    [ITEM_TRAIT_TYPE_WEAPON_NIRNHONED] = GetString(SI_FURYSARMORY_NIRN), [ITEM_TRAIT_TYPE_ARMOR_ORNATE] = GetString(SI_FURYSARMORY_ORN),
    [ITEM_TRAIT_TYPE_WEAPON_ORNATE] = GetString(SI_FURYSARMORY_ORN), [ITEM_TRAIT_TYPE_JEWELRY_ORNATE] = GetString(SI_FURYSARMORY_ORN),
    [ITEM_TRAIT_TYPE_WEAPON_POWERED] = GetString(SI_FURYSARMORY_POW), [ITEM_TRAIT_TYPE_WEAPON_PRECISE] = GetString(SI_FURYSARMORY_PREC),
    [ITEM_TRAIT_TYPE_JEWELRY_PROTECTIVE] = GetString(SI_FURYSARMORY_PROT),
        [ITEM_TRAIT_TYPE_ARMOR_REINFORCED] = GetString(SI_FURYSARMORY_REINF),
    [ITEM_TRAIT_TYPE_WEAPON_SHARPENED] = GetString(SI_FURYSARMORY_SHARP),
        [ITEM_TRAIT_TYPE_ARMOR_TRAINING] = GetString(SI_FURYSARMORY_TRAIN),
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

-- Whether a saved set holds exactly these worn pieces (the same item, or one that reads the same).
local function SameGear(set, gear)
    local mine = {}
    for _, g in ipairs(set.gear) do mine[g.e] = g end
    for _, g in ipairs(gear) do
        local s = mine[g.e]
        if not s or (s.u ~= g.u and A.ItemSig(s.link) ~= A.ItemSig(g.link)) then return false end
    end
    return true
end

function A.SetsFromWorn()
    local all = A.Sets()
    local bySet, order = {}, {}
    for _, e in ipairs(A.SET_SLOTS) do
        local link = GetItemLink(BAG_WORN, e)
        local name = link ~= "" and A.PieceInfo(link).set
        if name and not bySet[name] then
            bySet[name] = { name = name, slots = {}, gear = {} }
            order[#order + 1] = name
        end
        local b = name and bySet[name]
        if b then
            b.slots[#b.slots + 1] = e
            b.gear[#b.gear + 1] = { e = e, u = Id64ToString(GetItemUniqueId(BAG_WORN, e)), link = link }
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
            if not have and SlotKey(A.SetSlots(set)) == key and #(set.gear or {}) == #b.gear and SameGear(set, b.gear) then
                have = id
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

-- The sets you have on, made where missing, as one group. A group with the same sets in the same order
-- is used again. Returns its id, or nil.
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
