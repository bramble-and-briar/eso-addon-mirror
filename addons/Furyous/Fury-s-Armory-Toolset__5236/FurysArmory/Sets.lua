-- Fury's Armory Toolset: gear sets. Gear sets and groups are one list for every character on this PC.

local A = FurysArmory
A.setsInner = {}   -- what the Sets files share
local I = A.setsInner

-- A to Z
A.SET_KINDS = {
    { id = "armor",   label = GetString(SI_LIBFURY_W_ARMOR) },
    { id = "custom",  label = GetString(SI_FURYSARMORY_CUSTOM) },
    { id = "jewelry", label = GetString(SI_FURYSARMORY_JEWELRY) },
    { id = "monster", label = GetString(SI_FURYSARMORY_MONSTER) },
}
local KIND_NAME = {}
for _, k in ipairs(A.SET_KINDS) do KIND_NAME[k.id] = k.label end
KIND_NAME.kit = GetString(SI_LIBFURY_GEAR_CARRY_KIT)   -- made in LibFury's editor
function A.KindName(kind) return KIND_NAME[kind] or GetString(SI_FURYSARMORY_CUSTOM) end
A.LocName = A.KindName   -- older callers

-- top to bottom, as the character window shows them
A.SET_SLOTS = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local SLOT_NAME = {
    [EQUIP_SLOT_HEAD] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_HEAD)),
        [EQUIP_SLOT_SHOULDERS] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_SHOULDERS)),
        [EQUIP_SLOT_CHEST] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_CHEST)),
    [EQUIP_SLOT_HAND] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_HAND)),
        [EQUIP_SLOT_WAIST] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_WAIST)),
        [EQUIP_SLOT_LEGS] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_LEGS)),
    [EQUIP_SLOT_FEET] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_FEET)),
        [EQUIP_SLOT_NECK] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_NECK)),
        [EQUIP_SLOT_RING1] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_RING1)),
    [EQUIP_SLOT_RING2] = zo_strformat("<<1>>", GetString("SI_EQUIPSLOT", EQUIP_SLOT_RING2)),
        [EQUIP_SLOT_MAIN_HAND] = GetString(SI_FURYSARMORY_FRONT_BAR_MAIN_HAND),
    [EQUIP_SLOT_OFF_HAND] = GetString(SI_FURYSARMORY_FRONT_BAR_OFF_HAND),
        [EQUIP_SLOT_BACKUP_MAIN] = GetString(SI_FURYSARMORY_BACK_BAR_MAIN_HAND),
    [EQUIP_SLOT_BACKUP_OFF] = GetString(SI_FURYSARMORY_BACK_BAR_OFF_HAND),
}

function A.SlotName(e) return SLOT_NAME[e] or "?" end

-- The slots each preset ticks. Jewelry may leave its back bar out.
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

-- One list of gear sets for every character. The saved layout is in docs/CODE-NOTES.md.
local OLD_ORDER = { "body", "jewelry", "monster", "back", "oneoff", "mythic" }

-- The list lives in LibFury now (LibFury.Gear), shared with Fury's Quality of Life. sv.gearSets is
-- copied there once and stays here, untouched, as a backup.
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

-- This character's own sets and groups (saved before) move into the one list, once. A set with the
-- same name and slots as one already there is kept once. A preset's slots make it that preset,
-- anything else is Custom. The old lists stay under setsOld and groupsOld.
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
            g.sets[id] = { id = id, name = name, kind = A.KindOf(slots), slots = slots, gear = gear, at = set.at or os.time(),
                tags = CopyTags(set.tags) }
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

-- Stacking sets (variations and groups): Set 1, Set 2... in order
function A.SetHasMythic(set)
    for _, g in ipairs(set.gear or {}) do
        if A.PieceInfo(g.link).mythic then return true end
    end
    return false
end

-- Why set id can't join the list, or nil when it can: a slot an earlier set has, or a second
-- mythic. ("Feet is used by Ansuul's Torment.")
-- The names of the slots another set shares with these.
local function SharedSlots(mine, other)
    local theirs, clash = {}, {}
    for _, x in ipairs(A.SetSlots(other)) do theirs[x] = true end
    for _, e in ipairs(A.SET_SLOTS) do
        if mine[e] and theirs[e] then clash[#clash + 1] = A.SlotName(e) end
    end
    return clash
end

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
            local clash = SharedSlots(mine, other)
            if #clash > 0 then
                return zo_strformat(GetString(SI_FURYSARMORY_USED_BY), table.concat(clash, ", "), #clash == 1
                    and (GetString(SI_FURYSARMORY_IS)) or GetString(SI_FURYSARMORY_ARE), other.name)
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
        -- A carry kit is never worn, so it never stacks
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
        if A.OFF_OF[p.e] and A.PieceInfo(p.link).et == EQUIP_TYPE_TWO_HAND then
            taken[A.OFF_OF[p.e]] = true
        end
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

I.SlotKey = SlotKey
