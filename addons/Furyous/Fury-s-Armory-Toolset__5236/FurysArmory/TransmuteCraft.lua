-- Fury's Armory Toolset: making the crafted pieces a build misses, at the stations. See Transmute.lua.

local A = FurysArmory
local I = A.transmuteInner
local Clean, queued, Crafter, EnchantCheck = I.Clean, I.queued, I.Crafter, I.EnchantCheck

-- One piece waits in LibLazyCrafting's queue at a time; the next goes in when it is made, so Cancel
-- only has one request to take back.
local crafting = {}   -- reference -> the piece in the queue now { d, station, pattern, quality }
local craftList = {}  -- the pieces still to send, in order
local craftCount, craftMade = 0, 0
local SendNextPiece
-- How many pieces still wait, kept in saved data so the next login can say that a reload emptied the
-- queue (LibLazyCrafting keeps no queue across a reload)
local function SaveCraftLeft()
    local n = A.CraftPending()
    if n > 0 then A.Char().craftLeft = n else A.Char().craftLeft = nil end
end

-- LibLazyCrafting says so when it can make nothing more at a station; a request of ours still in its
-- queue there could not be made (wrong station, materials, style or trait)
local function NotMadeHere(station)
    if not I.llc then return end
    if station == CRAFTING_TYPE_ENCHANTING then
        local n = 0
        for u in pairs(queued) do
            if #I.llc:findItemByReference("FurysArmory" .. u) > 0 then n = n + 1 end
        end
        if n > 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GLYPH_NOT_MADE), n)) end
        return
    end
    for ref, p in pairs(crafting) do
        if p.station == station and #I.llc:findItemByReference(ref) > 0 then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_NOT_MADE), A.SlotName(p.d.e), GetItemSetName(p.d.set)))
        end
    end
end

function I.OnCrafted(event, station, result)
    if event == LLC_NO_FURTHER_CRAFT_POSSIBLE then
        NotMadeHere(station)
        return
    end
    if event ~= LLC_CRAFT_SUCCESS or type(result) ~= "table" or not result.reference then return end
    local p = crafting[result.reference]
    if not p then return end
    crafting[result.reference] = nil
    craftMade = craftMade + 1
    if result.bag and result.slot then EnchantCheck(result.bag, result.slot, p.d) end
    if #craftList > 0 then
        SendNextPiece()
        return
    end
    SaveCraftLeft()
    A.Msg(GetString(SI_FURYSARMORY_CRAFT_DONE))
    local id = A.Char().current
    if id then zo_callLater(function() A.LoadGear(id) end, 500) end
    zo_callLater(function() A.GlyphRun() end, 4000)
end

-- Missing pieces of crafted sets are queued with LibLazyCrafting and made at the set's crafting
-- stations; they go on when made, and their glyphs after them.
local ARMOR_PATTERN = {
    [EQUIP_SLOT_CHEST] = 1, [EQUIP_SLOT_FEET] = 2, [EQUIP_SLOT_HAND] = 3, [EQUIP_SLOT_HEAD] = 4,
    [EQUIP_SLOT_LEGS] = 5, [EQUIP_SLOT_SHOULDERS] = 6, [EQUIP_SLOT_WAIST] = 7,
}
local JEWELRY_PATTERN = { [EQUIP_SLOT_NECK] = 2, [EQUIP_SLOT_RING1] = 1, [EQUIP_SLOT_RING2] = 1 }
local WEAPON_PATTERN = {
    [WEAPONTYPE_BOW] = { CRAFTING_TYPE_WOODWORKING, 1 }, [WEAPONTYPE_SHIELD] = { CRAFTING_TYPE_WOODWORKING, 2 },
    [WEAPONTYPE_FIRE_STAFF] = { CRAFTING_TYPE_WOODWORKING, 3 }, [WEAPONTYPE_FROST_STAFF] = { CRAFTING_TYPE_WOODWORKING, 4 },
    [WEAPONTYPE_LIGHTNING_STAFF] = { CRAFTING_TYPE_WOODWORKING, 5 }, [WEAPONTYPE_HEALING_STAFF] = { CRAFTING_TYPE_WOODWORKING, 6 },
    [WEAPONTYPE_AXE] = { CRAFTING_TYPE_BLACKSMITHING, 1 }, [WEAPONTYPE_HAMMER] = { CRAFTING_TYPE_BLACKSMITHING, 2 },
    [WEAPONTYPE_SWORD] = { CRAFTING_TYPE_BLACKSMITHING, 3 }, [WEAPONTYPE_TWO_HANDED_AXE] = { CRAFTING_TYPE_BLACKSMITHING, 4 },
    [WEAPONTYPE_TWO_HANDED_HAMMER] = { CRAFTING_TYPE_BLACKSMITHING, 5 }, [WEAPONTYPE_TWO_HANDED_SWORD] = { CRAFTING_TYPE_BLACKSMITHING, 6 },
    [WEAPONTYPE_DAGGER] = { CRAFTING_TYPE_BLACKSMITHING, 7 },
}

-- Station and pattern for a description (nil when it can't be crafted: no weight or weapon named).
local function CraftPattern(d)
    if JEWELRY_PATTERN[d.e] then return CRAFTING_TYPE_JEWELRYCRAFTING, JEWELRY_PATTERN[d.e] end
    local base = ARMOR_PATTERN[d.e]
    if base then
        -- light chest = robe (pattern 1); other light pieces one up; medium +8; heavy +7
        if d.t == ARMORTYPE_LIGHT then return CRAFTING_TYPE_CLOTHIER, base == 1 and 1 or base + 1 end
        if d.t == ARMORTYPE_MEDIUM then return CRAFTING_TYPE_CLOTHIER, base + 8 end
        if d.t == ARMORTYPE_HEAVY then return CRAFTING_TYPE_BLACKSMITHING, base + 7 end
        return nil
    end
    local w = WEAPON_PATTERN[d.t]
    if w then return w[1], w[2] end
end

local function IsCraftedSet(d)
    return d and d.set and d.set ~= 0 and GetItemSetType(d.set) == ITEM_SET_TYPE_CRAFTED
end

-- How many missing pieces of the gear list Fury's Armory Toolset can queue for crafting.
function A.CraftableCount(rows)
    if not LibLazyCrafting then return 0 end
    local n = 0
    for _, r in ipairs(rows or {}) do
        if r.missing and IsCraftedSet(r.d) and CraftPattern(r.d) then n = n + 1 end
    end
    return n
end

-- Pieces still waiting for a station, and taking them out of LibLazyCrafting's queue.
function A.CraftPending()
    local n = #craftList
    for _ in pairs(crafting) do n = n + 1 end
    return n
end

function A.CancelCrafting()
    local n = A.CraftPending()
    if I.llc then
        for ref in pairs(crafting) do I.llc:cancelItemByReference(ref) end
    end
    crafting, craftList = {}, {}
    SaveCraftLeft()
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_CANCELLED), n))
end

-- After a login or /reloadui. Glyphs still to put on are kept in saved data: they are looked for again
-- and the missing ones queued again. Crafted pieces are not: say so once.
function A.ResumeMaking()
    if not A.IsOn() then return end
    local c = A.Char()
    if c.craftLeft and A.CraftPending() == 0 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_LOST), c.craftLeft))
        c.craftLeft = nil
    end
    if c.glyphs then A.GlyphRun() end
end

SendNextPiece = function()
    local crafter = Crafter()
    local p = table.remove(craftList, 1)
    if not (crafter and p) then return end
    craftCount = craftCount + 1
    local ref = "FurysArmoryGear" .. craftCount
    crafting[ref] = p
    crafter:CraftSmithingItemByLevel(p.pattern, true, 160, LLC_FREE_STYLE_CHOICE, (p.d.tr or 0) + 1, false, p.station, p.d.set, p.quality,
        true, ref)
    SaveCraftLeft()
end

-- The improvement materials the craftable rows take at quality q, summed per material, and how many
-- pieces.
-- The improvement materials one crafted piece takes up to a quality, added to the totals.
local function AddMats(need, order, station, q)
    for step = ITEM_FUNCTIONAL_QUALITY_NORMAL, q - 1 do
        local key = station .. ":" .. step
        if not need[key] then
            local name, _, have = GetSmithingImprovementItemInfo(station, step)
            need[key] = { name = Clean(name), count = 0, have = have }
            order[#order + 1] = need[key]
        end
        need[key].count = need[key].count + GetSmithingGuaranteedImprovementItemAmount(station, step)
    end
end

local function CraftMats(rows, q)
    local need, order, n = {}, {}, 0
    for _, r in ipairs(rows or {}) do
        local station = nil
        if r.missing and IsCraftedSet(r.d) then station = CraftPattern(r.d) end
        if station then
            n = n + 1
            AddMats(need, order, station, q)
        end
    end
    return order, n
end

-- The Craft missing pieces button: a menu of qualities, then one question that lists the
-- improvement materials; nothing is queued before the click on it. done(made) runs after.
function A.CraftAsk(anchor, rows, done)
    if not Crafter() or A.CraftPending() > 0 then return end
    local function Ask(q)
        local mats, n = CraftMats(rows, q)
        if n == 0 then return end
        local parts = {}
        for _, m in ipairs(mats) do
            parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_CRAFT_MAT), m.count, m.name, m.have)
        end
        local text = zo_strformat(GetString(SI_FURYSARMORY_CRAFT_ASK), n, Clean(GetString("SI_ITEMQUALITY", q)),
            #parts > 0 and table.concat(parts, ", ") or GetString(SI_FURYSARMORY_NONE))
        A.Theme.Confirm(GetString(SI_FURYSARMORY_CRAFT_BTN), text, GetString(SI_FURYSARMORY_CRAFT_BTN), function()
            local made = A.CraftMissing(rows, q)
            if done then done(made) end
        end)
    end
    ClearMenu()
    for q = ITEM_FUNCTIONAL_QUALITY_LEGENDARY, ITEM_FUNCTIONAL_QUALITY_NORMAL, -1 do
        AddMenuItem(Clean(GetString("SI_ITEMQUALITY", q)), function() Ask(q) end)
    end
    ShowMenu(anchor)
end

function A.CraftMissing(rows, quality)
    if not Crafter() or A.CraftPending() > 0 then return 0 end
    for _, r in ipairs(rows or {}) do
        local station, pattern = nil, nil
        if r.missing and IsCraftedSet(r.d) then station, pattern = CraftPattern(r.d) end
        if station then
            craftList[#craftList + 1] = { d = r.d, station = station, pattern = pattern, quality = quality or r.q
                or ITEM_FUNCTIONAL_QUALITY_LEGENDARY }
        end
    end
    local made = #craftList
    craftMade = 0
    if made == 1 then
        A.Msg(GetString(SI_FURYSARMORY_CRAFT_QUEUED_1))
    elseif made > 1 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_QUEUED_N), made))
    end
    SendNextPiece()
    return made
end
