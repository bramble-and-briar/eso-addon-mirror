-- Fury's Armory Toolset: help at a transmute station (2026.12.21.09).
--   Albert: "How do we hook into the transmute station?", "Never retrait unless it is cheaper than
--   creating new. Transmute crystals are hard to come by", "also give the user the choice in the
--   confirmation window", "when it is reconstructed you have to check the enchantment and if it is
--   different, have lazy set crafter make new ones and put them on the pieces".
--   At a transmute station, a window lists every piece the loaded variation still needs that the
--   station can fix: a close match with the wrong trait (retrait or reconstruct) or a missing piece
--   (reconstruct from the Sticker Book). The cheaper way is picked; a retrait that costs more than
--   reconstructing is never picked for you. One click runs them one at a time.
--   Afterwards every touched piece whose enchant differs from the build waits for a glyph: one you
--   have in your bag goes on at once; with LibLazyCrafting installed (it comes with Lazy Set
--   Crafter) the missing glyphs are made at your next enchanting table and go on by themselves.
-- Off until "Help at the transmute station" is ticked (FurysArmory_SV.transmute).
local A = FurysArmory
local function T() return A.Theme end
local function Clean(text) return zo_strformat("<<1>>", text or "") end

local EVENT_NAME = A.name .. "Transmute"
local GLYPH_EVENT = A.name .. "Glyphs"
local ROW_H, LEFT_W, WIN_W = 52, 380, 780

------------------------------------------------------------------------------
-- Glyphs: the glyph item for each enchant (LibLazyCrafting's glyph ids, the same at every level)
------------------------------------------------------------------------------
local GLYPH = {
    [ENCHANTMENT_SEARCH_CATEGORY_ABSORB_HEALTH] = 43573,
    [ENCHANTMENT_SEARCH_CATEGORY_ABSORB_MAGICKA] = 45868,
    [ENCHANTMENT_SEARCH_CATEGORY_ABSORB_STAMINA] = 45867,
    [ENCHANTMENT_SEARCH_CATEGORY_DAMAGE_HEALTH] = 45869,
    [ENCHANTMENT_SEARCH_CATEGORY_HEALTH] = 26580,
    [ENCHANTMENT_SEARCH_CATEGORY_MAGICKA] = 26582,
    [ENCHANTMENT_SEARCH_CATEGORY_STAMINA] = 26588,
    [ENCHANTMENT_SEARCH_CATEGORY_HEALTH_REGEN] = 26581,
    [ENCHANTMENT_SEARCH_CATEGORY_MAGICKA_REGEN] = 26583,
    [ENCHANTMENT_SEARCH_CATEGORY_STAMINA_REGEN] = 26589,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_SPELL_COST] = 45870,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_FEAT_COST] = 45871,
    [ENCHANTMENT_SEARCH_CATEGORY_POISON_RESISTANT] = 26586,
    [ENCHANTMENT_SEARCH_CATEGORY_POISONED_WEAPON] = 26587,
    [ENCHANTMENT_SEARCH_CATEGORY_FIRE_RESISTANT] = 26849,
    [ENCHANTMENT_SEARCH_CATEGORY_FIERY_WEAPON] = 26848,
    [ENCHANTMENT_SEARCH_CATEGORY_FROST_RESISTANT] = 5364,
    [ENCHANTMENT_SEARCH_CATEGORY_FROZEN_WEAPON] = 5365,
    [ENCHANTMENT_SEARCH_CATEGORY_SHOCK_RESISTANT] = 43570,
    [ENCHANTMENT_SEARCH_CATEGORY_CHARGED_WEAPON] = 26844,
    [ENCHANTMENT_SEARCH_CATEGORY_DISEASE_RESISTANT] = 26847,
    [ENCHANTMENT_SEARCH_CATEGORY_BEFOULED_WEAPON] = 26841,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_ARMOR] = 26845,
    [ENCHANTMENT_SEARCH_CATEGORY_DAMAGE_SHIELD] = 5366,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_POWER] = 26591,
    [ENCHANTMENT_SEARCH_CATEGORY_BERSERKER] = 54484,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_POTION_COOLDOWN] = 45875,
    [ENCHANTMENT_SEARCH_CATEGORY_INCREASE_POTION_EFFECTIVENESS] = 45874,
    [ENCHANTMENT_SEARCH_CATEGORY_DECREASE_PHYSICAL_DAMAGE] = 45885,
    [ENCHANTMENT_SEARCH_CATEGORY_INCREASE_PHYSICAL_DAMAGE] = 45883,
    [ENCHANTMENT_SEARCH_CATEGORY_DECREASE_SPELL_DAMAGE] = 45886,
    [ENCHANTMENT_SEARCH_CATEGORY_INCREASE_SPELL_DAMAGE] = 45884,
    [ENCHANTMENT_SEARCH_CATEGORY_REDUCE_BLOCK_AND_BASH] = 45873,
    [ENCHANTMENT_SEARCH_CATEGORY_INCREASE_BASH_DAMAGE] = 45872,
    [ENCHANTMENT_SEARCH_CATEGORY_PRISMATIC_ONSLAUGHT] = 68344,
    [ENCHANTMENT_SEARCH_CATEGORY_PRISMATIC_DEFENSE] = 68343,
    [ENCHANTMENT_SEARCH_CATEGORY_PRISMATIC_REGEN] = 166047,
}

local function KindName(kind) return Clean(GetString("SI_ENCHANTMENTSEARCHCATEGORYTYPE", kind)) end

-- 2026.12.21.29: the glyph item id for an enchant kind (the ESO-Hub export writes glyph ids)
function A.GlyphFor(kind)
    return kind and GLYPH[kind]
end

-- A piece by its unique id, worn or in the bag (the only places a glyph can go on).
local function FindByUid(u)
    for _, bag in ipairs({ BAG_WORN, BAG_BACKPACK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemLink(bag, slot) ~= "" and Id64ToString(GetItemUniqueId(bag, slot)) == u then return bag, slot end
        end
    end
    return nil
end

-- The best glyph in your bag for a piece: right enchant, fits the piece, the piece's quality first.
local function FindGlyph(bag, slot, g)
    local best, bestScore
    -- a glyph's item id is the same at every level: one below the piece's level would replace a
    -- full-strength enchant with a weak one, so it is never used
    local pieceCP = GetItemLinkRequiredChampionPoints(GetItemLink(bag, slot))
    for s = 0, GetBagSize(BAG_BACKPACK) - 1 do
        local link = GetItemLink(BAG_BACKPACK, s)
        local _, glyphCP = GetItemLinkGlyphMinLevels(link)
        if link ~= "" and GetItemLinkItemId(link) == GLYPH[g.k] and (glyphCP or 0) >= pieceCP and CanItemTakeEnchantment(bag, slot, BAG_BACKPACK, s) then
            local q = GetItemLinkFunctionalQuality(link)
            local score = (q == g.q and 100 or 0) + q
            if not best or score > bestScore then best, bestScore = s, score end
        end
    end
    return best
end

-- Where a glyph for this enchant is: "bag", "bank" or nil.
-- 2026.12.21.48: minCP = the piece's champion rank; a glyph below it doesn't count (FindGlyph never
-- uses one, so it used to stop the right glyph from being made)
local function GlyphWhere(kind, minCP)
    local id = GLYPH[kind]
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            local link = GetItemLink(bag, slot)
            if link ~= "" and GetItemLinkItemId(link) == id then
                local _, glyphCP = GetItemLinkGlyphMinLevels(link)
                if (glyphCP or 0) >= (minCP or 0) then return bag == BAG_BACKPACK and "bag" or "bank" end
            end
        end
    end
    return nil
end

-- 2026.12.21.48: is the piece anywhere a glyph can reach it again (worn, bag, bank)?
local function PieceKept(u)
    for _, bag in ipairs({ BAG_WORN, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemLink(bag, slot) ~= "" and Id64ToString(GetItemUniqueId(bag, slot)) == u then return true end
        end
    end
    return false
end

local llc, queued = nil, {}
local OnCrafted   -- below: a piece Fury's Armory Toolset asked for came out of the station
-- 2026.12.21.21: every style you know may be used for crafted pieces; LibLazyCrafting picks the
-- one you have the most style stones for
local function StyleTable()
    local t = {}
    for i = 1, GetNumValidItemStyles() do
        local id = GetValidItemStyleId(i)
        if id and id > 0 then t[id] = true end
    end
    return t
end
local function Crafter()
    if not LibLazyCrafting then return nil end
    -- registered the first time a glyph or piece is needed, never before (off means off)
    if not llc then
        llc = LibLazyCrafting:AddRequestingAddon("FurysArmory", true, function(...) if OnCrafted then OnCrafted(...) end end, nil, StyleTable)
    end
    return llc
end

-- Glyphs that no bag holds: made at the next enchanting table (LibLazyCrafting, when installed).
local bankTold = {}   -- 2026.12.21.48: pieces whose glyph in the bank was named this session
local function QueueGlyphs(list)
    local made = 0
    for _, g in ipairs(list) do
        local bag, slot = FindByUid(g.u)
        local link = bag and GetItemLink(bag, slot)
        local cp = 0
        if link then cp = GetItemLinkRequiredChampionPoints(link) end
        local where = bag and GlyphWhere(g.k, cp)
        if where == "bank" and not bankTold[g.u] then
            bankTold[g.u] = true
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_GLYPH_BANK_MSG), KindName(g.k), Clean(GetItemLinkName(link))))
        end
        if bag and not queued[g.u] and not where then
            local crafter = Crafter()
            if crafter then
                local isCP = cp > 0
                local level = LibLazyCrafting.closestGlyphLevel(isCP, isCP and cp or GetItemLinkRequiredLevel(link))
                crafter:CraftEnchantingGlyphDesiredResult(isCP, level, GLYPH[g.k], g.q, true, "FurysArmory" .. g.u, 1)
                queued[g.u] = true
                made = made + 1
            end
        end
    end
    if made == 1 then
        A.Msg(GetString(SI_FURYSARMORY_TM_GLYPH_QUEUED_1))
    elseif made > 1 then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_GLYPH_QUEUED_N), made))
    end
end

local glyphListening, glyphSoon = false, false
local function GlyphListen(on)
    if on == glyphListening then return end
    glyphListening = on
    if on then
        EVENT_MANAGER:RegisterForEvent(GLYPH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bag, slot, isNew)
            if not isNew or glyphSoon or not IsItemEnchantment(bag, slot) then return end
            glyphSoon = true
            zo_callLater(function()
                glyphSoon = false
                A.GlyphRun()
            end, 500)
        end)
        EVENT_MANAGER:AddFilterForEvent(GLYPH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, BAG_BACKPACK)
    else
        EVENT_MANAGER:UnregisterForEvent(GLYPH_EVENT, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
    end
end

-- Puts glyphs on the pieces that wait for one, one at a time; queues the ones you don't have.
function A.GlyphRun()
    if not A.IsOn() then return end
    local c = A.Char()
    local list = c.glyphs
    if not list or #list == 0 then
        c.glyphs = nil
        GlyphListen(false)
        return
    end
    for i = #list, 1, -1 do
        local g = list[i]
        local bag, slot = FindByUid(g.u)
        if not bag and not PieceKept(g.u) then
            -- 2026.12.21.48: sold, deconstructed or given away: it no longer waits for a glyph
            table.remove(list, i)
        elseif bag then
            if A.EnchantKind(GetItemLinkFinalEnchantId(GetItemLink(bag, slot))) == g.k then
                table.remove(list, i)
            else
                local glyph = FindGlyph(bag, slot, g)
                if glyph then
                    EnchantItem(bag, slot, BAG_BACKPACK, glyph)
                    table.remove(list, i)
                    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_GLYPH_ON), KindName(g.k), Clean(GetItemLinkName(GetItemLink(bag, slot)))))
                    -- the next one once the game has answered this one
                    zo_callLater(function() A.GlyphRun() end, 700)
                    return
                end
            end
        end
    end
    QueueGlyphs(list)
    if #list == 0 then c.glyphs = nil end
    GlyphListen(#list > 0)
end

-- After the station: a piece whose enchant differs from the build waits for a glyph.
local function EnchantCheck(bag, slot, d)
    local want = A.EnchantKind(d.en)
    if not want or not GLYPH[want] then return end
    local link = GetItemLink(bag, slot)
    if A.EnchantKind(GetItemLinkFinalEnchantId(link)) == want then return end
    local c = A.Char()
    c.glyphs = c.glyphs or {}
    local u = Id64ToString(GetItemUniqueId(bag, slot))
    for _, g in ipairs(c.glyphs) do
        if g.u == u then g.k = want return end
    end
    c.glyphs[#c.glyphs + 1] = { u = u, k = want, q = GetItemLinkFunctionalQuality(link) }
end

-- 2026.12.21.30 (Albert: "armory toolset never asked me to update my enchantments on my gear"):
-- worn pieces of an imported build whose enchant isn't the one the build wants, for any piece,
-- not only the ones just made. Returns rows { bag, slot, d, has }.
function A.EnchantFixes(snap)
    local out = {}
    if not snap or not snap.hubGear then return out end
    local _, rows = A.HubMatch(snap.hubGear, nil, snap.noNear)
    for _, r in ipairs(rows or {}) do
        local it = r.item
        local want = A.EnchantKind(r.d.en)
        if it and it.bag == BAG_WORN and want and GLYPH[want] then
            local has = A.EnchantKind(GetItemLinkFinalEnchantId(it.link))
            if has ~= want then out[#out + 1] = { bag = it.bag, slot = it.slot, d = r.d, has = has } end
        end
    end
    return out
end

-- The lines of the question: "Chest: has Health, wants Magicka".
function A.EnchantFixText(list)
    local lines = {}
    for _, f in ipairs(list) do
        local has = f.has and KindName(f.has) or GetString(SI_FURYSARMORY_NONE)
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ENCHANT_FIX_LINE), A.SlotName(f.slot), has, KindName(A.EnchantKind(f.d.en)))
    end
    return table.concat(lines, "\n")
end

-- Puts the build's glyphs on those pieces: yours first, the rest queued for an enchanting table.
function A.FixEnchants(list)
    for _, f in ipairs(list) do EnchantCheck(f.bag, f.slot, f.d) end
    A.GlyphRun()
end

-- 2026.12.21.25 (Albert: "just send it one piece at a time?"): one piece waits in LibLazyCrafting's
-- queue at a time; the next goes in when it is made, so Cancel only has one request to take back.
local crafting = {}   -- reference -> the piece in the queue now { d, station, pattern, quality }
local craftList = {}  -- the pieces still to send, in order
local craftCount, craftMade = 0, 0
local SendNextPiece
-- 2026.12.21.37: how many pieces still wait, kept in saved data so the next login can say that a
-- reload emptied the queue (LibLazyCrafting keeps no queue across a reload)
local function SaveCraftLeft()
    local n = A.CraftPending()
    if n > 0 then A.Char().craftLeft = n else A.Char().craftLeft = nil end
end
-- 2026.12.21.37: LibLazyCrafting says so when it can make nothing more at a station; a request of
-- ours still in its queue there could not be made (wrong station, materials, style or trait)
local function NotMadeHere(station)
    if not llc then return end
    if station == CRAFTING_TYPE_ENCHANTING then
        local n = 0
        for u in pairs(queued) do
            if #llc:findItemByReference("FurysArmory" .. u) > 0 then n = n + 1 end
        end
        if n > 0 then A.Msg(zo_strformat(GetString(SI_FURYSARMORY_GLYPH_NOT_MADE), n)) end
        return
    end
    for ref, p in pairs(crafting) do
        if p.station == station and #llc:findItemByReference(ref) > 0 then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_NOT_MADE), A.SlotName(p.d.e), GetItemSetName(p.d.set)))
        end
    end
end
OnCrafted = function(event, station, result)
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

------------------------------------------------------------------------------
-- 2026.12.21.21 (Albert: "I still want to build missing crafted sets if they are missing"; card:
-- "Fury's own queue"): missing pieces of crafted sets are queued with LibLazyCrafting and made at
-- the set's crafting stations; they go on when made, and their glyphs after them.
------------------------------------------------------------------------------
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

-- 2026.12.21.25 (Albert: "Clearing that queue takes a reload. fix this"): pieces still waiting
-- for a station, and taking them out of LibLazyCrafting's queue.
function A.CraftPending()
    local n = #craftList
    for _ in pairs(crafting) do n = n + 1 end
    return n
end

function A.CancelCrafting()
    local n = A.CraftPending()
    if llc then
        for ref in pairs(crafting) do llc:cancelItemByReference(ref) end
    end
    crafting, craftList = {}, {}
    SaveCraftLeft()
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_CRAFT_CANCELLED), n))
end

-- 2026.12.21.37: after a login or /reloadui. Glyphs still to put on are kept in saved data: they
-- are looked for again and the missing ones queued again. Crafted pieces are not: say so once.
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
    crafter:CraftSmithingItemByLevel(p.pattern, true, 160, LLC_FREE_STYLE_CHOICE, (p.d.tr or 0) + 1, false, p.station, p.d.set, p.quality, true, ref)
    SaveCraftLeft()
end

-- 2026.12.21.48 (Albert: ask which quality and show the materials first): the improvement
-- materials the craftable rows take at quality q, summed per material, and how many pieces.
local function CraftMats(rows, q)
    local need, order, n = {}, {}, 0
    for _, r in ipairs(rows or {}) do
        local station = nil
        if r.missing and IsCraftedSet(r.d) then station = CraftPattern(r.d) end
        if station then
            n = n + 1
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
            craftList[#craftList + 1] = { d = r.d, station = station, pattern = pattern, quality = quality or r.q or ITEM_FUNCTIONAL_QUALITY_LEGENDARY }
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

------------------------------------------------------------------------------
-- What the station can fix
------------------------------------------------------------------------------
local function TypeOf(link)
    if GetItemLinkItemType(link) == ITEMTYPE_WEAPON then return GetItemLinkWeaponType(link) end
    return GetItemLinkArmorType(link)
end

local function Currency()
    if GetNumItemReconstructionCurrencyOptions() < 1 then return nil end
    return GetItemReconstructionCurrencyOptionType(1)
end
local function Have(cur) return GetCurrencyAmount(cur, GetCurrencyPlayerStoredLocation(cur)) end
local function CurName(cur) return Clean(GetCurrencyName(cur, false, false)) end
local function TraitName(tr) return Clean(GetString("SI_ITEMTRAITTYPE", tr)) end

-- The Sticker Book piece for a description: pieceId, its link; or nil and why not.
local function PieceFor(d)
    if not d.set or d.set == 0 or GetNumItemSetCollectionPieces(d.set) == 0 then return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_BOOK) end
    for i = 1, GetNumItemSetCollectionPieces(d.set) do
        local pieceId = GetItemSetCollectionPieceInfo(d.set, i)
        local link = GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE)
        if A.PieceFits(link, d.e) and (d.t == 0 or TypeOf(link) == d.t) then
            if not IsItemSetCollectionPieceUnlocked(pieceId) then return nil, GetString(SI_FURYSARMORY_TM_WHY_LOCKED) end
            if d.tr == 0 then return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_TRAIT) end
            if not IsTraitKnownForItem(pieceId, d.tr) then return nil, zo_strformat(GetString(SI_FURYSARMORY_TM_WHY_TRAIT), TraitName(d.tr)) end
            return pieceId, link
        end
    end
    return nil, GetString(SI_FURYSARMORY_TM_WHY_NO_PIECE)
end

-- 2026.12.21.17 (Albert: "there is no indication of how to build my missing gear"): how to get a
-- piece you don't have, for the missing gear list and the checklist's Gear row. Returns the text and
-- true when a Transmute Station can reconstruct it.
function A.GearHow(d)
    if not d or not d.set or d.set == 0 then return "" end
    if GetItemSetType(d.set) == ITEM_SET_TYPE_CRAFTED then return GetString(SI_FURYSARMORY_GEAR_HOW_CRAFT) end
    local pieceId, why = PieceFor(d)
    if not pieceId then return why end
    local cur = Currency()
    local text
    if cur then
        text = zo_strformat(GetString(SI_FURYSARMORY_GEAR_HOW_REBUILD), GetItemReconstructionCurrencyOptionCost(d.set, cur), CurName(cur))
    else
        text = GetString(SI_FURYSARMORY_GEAR_HOW_REBUILD_ANY)
    end
    if not A.TransmuteOn() then text = text .. " " .. GetString(SI_FURYSARMORY_GEAR_HOW_TURN_ON) end
    return text, true
end

-- Can this piece of yours just get the build's trait? (same set, same weight or weapon)
local RETRAIT_BAGS = { [BAG_BACKPACK] = true, [BAG_WORN] = true, [BAG_BANK] = true, [BAG_SUBSCRIBER_BANK] = true }
local function CanRetrait(it, d)
    if not it.slot or not RETRAIT_BAGS[it.bag] or d.tr == 0 then return false end
    local link = it.link
    if GetItemLinkTraitInfo(link) == d.tr then return false end
    if (select(6, GetItemLinkSetInfo(link, false))) ~= d.set then return false end
    if d.t ~= 0 and TypeOf(link) ~= d.t then return false end
    return CanItemBeRetraited(it.bag, it.slot) and IsItemTraitKnownForRetraitResult(it.bag, it.slot, d.tr)
end

-- Only the enchant differs: nothing for the station (a glyph is enough).
local function EnchantOnly(it, d)
    local link = it.link
    return (d.tr == 0 or GetItemLinkTraitInfo(link) == d.tr) and (d.t == 0 or TypeOf(link) == d.t)
        and (select(6, GetItemLinkSetInfo(link, false))) == d.set
end

-- 2026.12.23.04 (full review A3-3, Albert: "Do it"): two builds can share one piece. A trait
-- change for one build changes that very piece, and the other build still finds it by its id
-- and wears it with the new trait. So: the pieces this character's saved variations, shared
-- builds and gear sets hold, by their own id, with the trait they were saved with. A piece that
-- is saved somewhere with the trait it has right now is wanted as it is by that build.
local function SavedAsIs()
    local traits = {}
    local function Add(gear)
        for _, g in ipairs(gear or {}) do
            if g.u and g.link then
                traits[g.u] = traits[g.u] or {}
                traits[g.u][GetItemLinkTraitInfo(g.link)] = true
            end
        end
    end
    for _, var in pairs(A.Char().vars or {}) do
        if var.snap then Add(A.VarSnap(var).gear) end
    end
    for n in pairs(A.Shared().vars or {}) do
        local var = A.Var("s" .. n)
        if var and var.snap then Add(A.VarSnap(var).gear) end
    end
    for _, set in pairs(A.Sets()) do Add(set.gear) end
    return traits
end

-- One row per piece: { d, item, name, want, opts = { { kind, cost, cur, piece, link } }, pick, why }
local function Collect(snap)
    local found = {}
    local asIs
    if snap.hubGear then
        local _, hubRows = A.HubMatch(snap.hubGear, nil, snap.noNear)
        for _, r in ipairs(hubRows) do
            if not r.item then
                found[#found + 1] = { d = r.d }
            elseif #r.why > 0 and not EnchantOnly(r.item, r.d) then
                found[#found + 1] = { d = r.d, item = r.item, why = table.concat(r.why, "; ") }
            end
        end
    else
        for _, p in ipairs(A.GearPlan(snap)) do
            if p.src == "missing" and p.g.link then found[#found + 1] = { d = A.HubPiece(p.g.e, p.g.link), q = GetItemLinkFunctionalQuality(p.g.link) } end
        end
    end
    local cur = Currency()
    local rows = {}
    for _, f in ipairs(found) do
        local d = f.d
        local row = { d = d, item = f.item, opts = {} }
        local piece, link = PieceFor(d)
        local rebuild = piece and cur and GetItemReconstructionCurrencyOptionCost(d.set, cur)
        if rebuild then
            row.opts[#row.opts + 1] = { kind = "rebuild", cost = rebuild, cur = cur, piece = piece, link = link,
                                        min = GetItemLinkFunctionalQuality(link), skill = GetItemLinkCraftingSkillType(link) }
            -- 2026.12.21.11 (Albert: "you can make any quality at the station. make that a choice"):
            -- the saved piece's quality when known, else the lowest (no improvement materials)
            local min = row.opts[#row.opts].min
            row.q = (f.q and f.q > min and f.q <= ITEM_FUNCTIONAL_QUALITY_LEGENDARY) and f.q or min
        end
        if f.item and CanRetrait(f.item, d) then
            local cost, rcur = GetItemRetraitCost()
            -- 2026.12.23.01 (full review A8): a piece you locked is never picked for a trait
            -- change by the window itself (it can't be undone); you can still choose it.
            asIs = asIs or SavedAsIs()
            local mine = f.item.u and asIs[f.item.u]
            row.opts[#row.opts + 1] = { kind = "retrait", cost = cost, cur = rcur,
                                        locked = IsItemPlayerLocked(f.item.bag, f.item.slot),
                                        used = mine ~= nil and mine[GetItemLinkTraitInfo(f.item.link)] == true }
        end
        if not piece then row.why = link end
        row.name = f.item and Clean(GetItemLinkName(f.item.link)) or (piece and Clean(GetItemLinkName(link))) or A.HubPieceText(d)
        if f.item then
            row.want = f.why
        else
            row.want = d.tr ~= 0 and zo_strformat(GetString(SI_FURYSARMORY_TM_WANTS), TraitName(d.tr)) or ""
        end
        -- the cheaper way; a retrait only when it costs less than making the piece new
        local re, rt
        for _, o in ipairs(row.opts) do
            if o.kind == "rebuild" then re = o else rt = o end
        end
        row.retraitMore = rt and re and rt.cost >= re.cost
        if rt and rt.locked and row.want then
            row.want = row.want .. (row.want ~= "" and "; " or "") .. GetString(SI_FURYSARMORY_TM_LOCKED_NOT_PICKED)
        end
        if rt and rt.used and not rt.locked and row.want then
            row.want = row.want .. (row.want ~= "" and "; " or "") .. GetString(SI_FURYSARMORY_TM_USED_NOT_PICKED)
        end
        if re and rt and rt.cur == re.cur and rt.cost < re.cost and not rt.locked and not rt.used then
            row.pick = "retrait"
        elseif re then
            row.pick = "rebuild"
        else
            row.pick = "skip"
        end
        rows[#rows + 1] = row
    end
    return rows
end

------------------------------------------------------------------------------
-- The window
------------------------------------------------------------------------------
local win, rows, varName, run
local built = false
local pool = { label = {}, drop = {}, qdrop = {}, why = {}, head = {}, all = {} }

local function Ctl(kind, n)
    local c = pool[kind][n]
    if c then return c end
    local name = "FurysArmoryTransmute" .. kind .. n
    if kind == "drop" or kind == "qdrop" or kind == "all" then
        c = T().DropDown(name, win)
        c:SetHeight(30)
    else
        c = WINDOW_MANAGER:CreateControl(name, win, CT_LABEL)
        c:SetFont(kind == "head" and T().FONT_HEADER or (kind == "label" and T().FONT_BODY or T().FONT_SMALL))
        c:SetColor((kind == "head" and T().BLUE or (kind == "why" and T().BAD or T().TEXT)):UnpackRGBA())
        c:SetWrapMode(TEXT_WRAP_MODE_ELLIPSIS)
    end
    pool[kind][n] = c
    return c
end

-- Improvement materials to reach quality q from the piece's lowest: { { name, count, have } }
local function Mats(o, q)
    local list = {}
    for step = o.min, q - 1 do
        local name, _, have = GetSmithingImprovementItemInfo(o.skill, step)
        list[#list + 1] = { name = Clean(name), count = GetSmithingGuaranteedImprovementItemAmount(o.skill, step), have = have }
    end
    return list
end

local function QualityText(o, q)
    local quality = Clean(GetString("SI_ITEMQUALITY", q))
    local mats = Mats(o, q)
    if #mats == 0 then return zo_strformat(GetString(SI_FURYSARMORY_TM_QUALITY_FREE), quality) end
    local parts = {}
    for _, m in ipairs(mats) do parts[#parts + 1] = m.count .. " " .. m.name end
    return zo_strformat(GetString(SI_FURYSARMORY_TM_QUALITY), quality, table.concat(parts, ", "))
end

local function OptText(row, o)
    if o.kind == "rebuild" then return zo_strformat(GetString(SI_FURYSARMORY_TM_REBUILD), o.cost, CurName(o.cur)) end
    if row.retraitMore then return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT_MORE), o.cost, CurName(o.cur)) end
    for _, x in ipairs(row.opts) do
        if x.kind == "rebuild" then return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT_CHEAPER), o.cost, CurName(o.cur)) end
    end
    return zo_strformat(GetString(SI_FURYSARMORY_TM_RETRAIT), o.cost, CurName(o.cur))
end

local function Picked(row)
    for _, o in ipairs(row.opts) do
        if o.kind == row.pick then return o end
    end
    return nil
end

local Draw
local function Draw_()
    for _, list in pairs(pool) do
        for _, c in pairs(list) do c:SetHidden(true) end
    end
    local muted = T().HEX and T().HEX.MUTED or "8A86B0"
    local y, n, heads = 96, 0, 0
    local function Head(text)
        heads = heads + 1
        local h = Ctl("head", heads)
        h:ClearAnchors()
        h:SetAnchor(TOPLEFT, win, TOPLEFT, 20, y)
        h:SetText(text)
        h:SetHidden(false)
        y = y + 30
    end
    local function Left(text, want)
        n = n + 1
        local l = Ctl("label", n)
        l:ClearAnchors()
        l:SetAnchor(TOPLEFT, win, TOPLEFT, 24, y)
        l:SetDimensions(LEFT_W, ROW_H - 4)
        l:SetText(text .. ((want and want ~= "") and ("\n|c" .. muted .. want .. "|r") or ""))
        l:SetHidden(false)
        return n
    end
    -- fixable rows first (close matches, then missing pieces), then the ones the station can't do
    local groups = {
        { head = GetString(SI_FURYSARMORY_TM_GROUP_CLOSE), test = function(r) return r.item and #r.opts > 0 end },
        { head = GetString(SI_FURYSARMORY_TM_GROUP_MISSING), test = function(r) return not r.item and #r.opts > 0 end },
        { head = GetString(SI_FURYSARMORY_TM_GROUP_CANT), test = function(r) return #r.opts == 0 end },
    }
    -- 2026.12.21.23 (Albert: "there should be a change all qualities dropdown"): one drop-down sets
    -- the quality of every reconstructed piece (each stays at least at its own lowest)
    local rebuilds, common = {}, nil
    for _, row in ipairs(rows) do
        local o = Picked(row)
        if o and o.kind == "rebuild" then
            rebuilds[#rebuilds + 1] = { row = row, o = o }
            if common == nil then common = row.q elseif common ~= row.q then common = false end
        end
    end
    local all = Ctl("all", 1)
    if #rebuilds > 1 then
        local qs = { { id = 0, label = GetString(SI_FURYSARMORY_TM_ALL_MIXED) } }
        for q = ITEM_FUNCTIONAL_QUALITY_NORMAL, ITEM_FUNCTIONAL_QUALITY_LEGENDARY do
            qs[#qs + 1] = { id = q, label = Clean(GetString("SI_ITEMQUALITY", q)) }
        end
        all:ClearAnchors()
        all:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, y - 2)
        T().SetDrop(all, { prefix = GetString(SI_FURYSARMORY_TM_ALL_QUALITY), choices = qs, value = common or 0, allId = 0, min = 200,
            tip = GetString(SI_FURYSARMORY_TM_ALL_QUALITY_TIP),
            onPick = function(v)
                if v == 0 then return end
                for _, r in ipairs(rebuilds) do r.row.q = zo_max(v, r.o.min) end
                Draw()
            end })
        all:SetHidden(run ~= nil)
        y = y + 38
    end
    local need, mats = {}, {}
    for _, g in ipairs(groups) do
        local any = false
        for _, row in ipairs(rows) do
            if g.test(row) then
                if not any then Head(g.head) any = true end
                local i = Left(row.name, row.want)
                if #row.opts > 0 then
                    local drop = Ctl("drop", i)
                    local choices = {}
                    for _, o in ipairs(row.opts) do choices[#choices + 1] = { id = o.kind, label = OptText(row, o) } end
                    choices[#choices + 1] = { id = "skip", label = GetString(SI_FURYSARMORY_TM_SKIP) }
                    drop:ClearAnchors()
                    drop:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, y + 4)
                    T().SetDrop(drop, { choices = choices, value = row.pick, allId = "", min = WIN_W - LEFT_W - 60,
                        tip = GetString(SI_FURYSARMORY_TM_PICK_TIP),
                        onPick = function(v)
                            row.pick = v
                            Draw()
                        end })
                    drop:SetHidden(run ~= nil)
                    local o = Picked(row)
                    if o then need[o.cur] = (need[o.cur] or 0) + o.cost end
                    if o and o.kind == "rebuild" then
                        local qd = Ctl("qdrop", i)
                        local qs = {}
                        for q = o.min, ITEM_FUNCTIONAL_QUALITY_LEGENDARY do qs[#qs + 1] = { id = q, label = QualityText(o, q) } end
                        qd:ClearAnchors()
                        qd:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, y + 38)
                        T().SetDrop(qd, { choices = qs, value = row.q, allId = -1, min = WIN_W - LEFT_W - 60,
                            tip = GetString(SI_FURYSARMORY_TM_QUALITY_TIP),
                            onPick = function(v)
                                row.q = v
                                Draw()
                            end })
                        qd:SetHidden(run ~= nil)
                        for _, m in ipairs(Mats(o, row.q)) do
                            local key = m.name
                            mats[key] = mats[key] or { count = 0, have = m.have }
                            mats[key].count = mats[key].count + m.count
                        end
                        y = y + 34
                    end
                else
                    local why = Ctl("why", i)
                    why:ClearAnchors()
                    why:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, y + 8)
                    why:SetDimensions(WIN_W - LEFT_W - 60, ROW_H - 10)
                    why:SetColor(T().BAD:UnpackRGBA())
                    why:SetText(row.why or "")
                    why:SetHidden(false)
                end
                y = y + ROW_H
            end
        end
    end
    -- the enchants these pieces will need
    local enchants = {}
    for _, row in ipairs(rows) do
        local o = Picked(row)
        local want = A.EnchantKind(row.d.en)
        if o and want and GLYPH[want] then
            local link = row.item and row.item.link
            if o.kind == "rebuild" then link = GetItemSetCollectionPieceItemLink(o.piece, LINK_STYLE_DEFAULT, row.d.tr) end
            local has = A.EnchantKind(GetItemLinkFinalEnchantId(link))
            if has ~= want then enchants[#enchants + 1] = { row = row, has = has, want = want, cp = GetItemLinkRequiredChampionPoints(link) } end
        end
    end
    if #enchants > 0 then
        Head(GetString(SI_FURYSARMORY_TM_GROUP_ENCHANT))
        for _, e in ipairs(enchants) do
            local i = Left(e.row.name, zo_strformat(GetString(SI_FURYSARMORY_DIFF_HAS_WANTS), e.has and KindName(e.has) or GetString(SI_FURYSARMORY_NONE), KindName(e.want)))
            local where = GlyphWhere(e.want, e.cp)
            local text = where == "bag" and GetString(SI_FURYSARMORY_TM_GLYPH_BAG) or (where == "bank" and GetString(SI_FURYSARMORY_TM_GLYPH_BANK)
                or (LibLazyCrafting and GetString(SI_FURYSARMORY_TM_GLYPH_MAKE) or GetString(SI_FURYSARMORY_TM_GLYPH_HAND)))
            local w = Ctl("why", i)
            w:ClearAnchors()
            w:SetAnchor(TOPLEFT, win, TOPLEFT, 24 + LEFT_W + 12, y + 8)
            w:SetDimensions(WIN_W - LEFT_W - 60, ROW_H - 10)
            w:SetColor(((where or LibLazyCrafting) and T().TEXT or T().WARN):UnpackRGBA())
            w:SetText(text)
            w:SetHidden(false)
            y = y + ROW_H
        end
    end
    -- totals: Transmute Crystals needed against what you have
    local parts, short, any = {}, false, false
    for cur, amount in pairs(need) do
        any = true
        local have = Have(cur)
        if amount > have then short = true end
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TM_TOTAL), CurName(cur), amount, have)
    end
    -- improvement materials for the qualities picked
    for name, m in pairs(mats) do
        if m.count > m.have then short = true end
        parts[#parts + 1] = zo_strformat(GetString(SI_FURYSARMORY_TM_TOTAL), name, m.count, m.have)
    end
    -- 2026.12.21.23 (Albert's screenshot: drop-downs ran past the window's edge): every drop-down
    -- gets the widest one's width, and the window grows to hold them
    local dropW = WIN_W - LEFT_W - 60
    for _, kind in ipairs({ "drop", "qdrop" }) do
        for _, c in pairs(pool[kind]) do
            if not c:IsControlHidden() then dropW = zo_max(dropW, c:GetWidth()) end
        end
    end
    for _, kind in ipairs({ "drop", "qdrop" }) do
        for _, c in pairs(pool[kind]) do c:SetWidth(dropW) end
    end
    local width = zo_max(WIN_W, 24 + LEFT_W + 12 + dropW + 24)
    win:SetWidth(width)
    local tot = win:GetNamedChild("Total")
    tot:ClearAnchors()
    tot:SetAnchor(TOPLEFT, win, TOPLEFT, 20, y + 8)
    tot:SetText(table.concat(parts, "    "))
    tot:SetWidth(width - 40)
    tot:SetColor((short and T().BAD or T().SUB):UnpackRGBA())
    FurysArmoryTransmuteGo:SetEnabled(any and not short and run == nil)
    FurysArmoryTransmuteStop:SetHidden(run == nil)
    win:SetHeight(y + 130)
end
Draw = Draw_

local function Hint(text) win:GetNamedChild("Hint"):SetText(text) end

local function Build()
    if built then return end
    built = true
    win = FurysArmoryTransmute
    T().Window(win)
    T().CloseTip(win:GetNamedChild("Close"))
    local tot = WINDOW_MANAGER:CreateControl("FurysArmoryTransmuteTotal", win, CT_LABEL)
    tot:SetFont(T().FONT_BODY)
    local go = T().Button("FurysArmoryTransmuteGo", win, GetString(SI_FURYSARMORY_TM_GO), function() A.TransmuteGo() end,
        GetString(SI_FURYSARMORY_TM_GO_TIP), "main")
    go:SetAnchor(BOTTOMLEFT, win, BOTTOMLEFT, 16, -14)
    local close = T().Button("FurysArmoryTransmuteDone", win, GetString(SI_FURYSARMORY_CLOSE), function() A.HideTransmute() end,
        GetString(SI_FURYSARMORY_CLOSES_THIS_WINDOW))
    close:SetAnchor(LEFT, go, RIGHT, 8, 0)
    -- 2026.12.21.24 (Albert: "there is a stop button?"): stops after the piece being made now
    local stop = T().Button("FurysArmoryTransmuteStop", win, GetString(SI_LIBFURY_W_STOP), function()
        if run then
            run.stop = true
            Hint(GetString(SI_FURYSARMORY_TM_STOPPING))
        end
    end, GetString(SI_FURYSARMORY_TM_STOP_TIP))
    stop:SetAnchor(LEFT, close, RIGHT, 8, 0)
    stop:SetHidden(true)
    T().SkinAll(win)
end

function A.HideTransmute()
    if run then run.stop = true end   -- closing the window stops before the next piece
    if win then win:SetHidden(true) end
end

-- Closes by itself when you leave the station (unless it is still working).
local function WatchStation()
    if not win or win:IsHidden() then return end
    if GetInteractionType() ~= INTERACTION_RETRAIT and not run then
        win:SetHidden(true)
        return
    end
    zo_callLater(WatchStation, 1000)
end

function A.ShowTransmute(quiet)
    if not A.IsOn() then return end
    if run then return end   -- still working: the list on screen is the one being worked through
    local c = A.Char()
    local var = c.current and A.Var(c.current)
    if not var then
        if not quiet then A.Msg(GetString(SI_FURYSARMORY_TM_NOTHING)) end
        return
    end
    local found = Collect(A.VarSnap(var))
    if #found == 0 then
        if not quiet then A.Msg(GetString(SI_FURYSARMORY_TM_NOTHING)) end
        return
    end
    Build()
    rows, varName = found, var.name
    A.Theme.SetTitle(win, GetString(SI_FURYSARMORY_TM_TITLE), A.version)
    Hint(zo_strformat(GetString(SI_FURYSARMORY_TM_HINT), varName))
    Draw()
    win:SetHidden(false)
    if A.Theme.OnTop then A.Theme.OnTop(win) end
    zo_callLater(WatchStation, 1000)
end

------------------------------------------------------------------------------
-- Running: one piece at a time, each waits for the game's answer
------------------------------------------------------------------------------
local function BagUids()
    local seen = {}
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if GetItemLink(BAG_BACKPACK, slot) ~= "" then seen[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))] = true end
    end
    return seen
end

local function Finish(stopText)
    local r = run
    run = nil
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Run", EVENT_RETRAIT_RESPONSE)
    EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Run", EVENT_RECONSTRUCT_RESPONSE)
    if stopText then
        A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_STOPPED), r.list[r.i] and r.list[r.i].row.name or "", stopText))
    end
    A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_DONE), r.done, #r.list))
    A.HideTransmute()
    -- the new pieces go on, and the glyphs after them
    local id = A.Char().current
    if r.done > 0 and id then zo_callLater(function() A.LoadGear(id) end, 500) end
    zo_callLater(function() A.GlyphRun() end, 4000)
end

local tokenSeq = 0   -- one count for every run, so an old run's 15 s timer never matches a new run
local Step
local function Next() zo_callLater(function() Step() end, 400) end

local function Timeout(token)
    zo_callLater(function()
        if run and run.token == token then Finish(GetString(SI_FURYSARMORY_TM_NO_ANSWER)) end
    end, 15000)
end

Step = function()
    if not run then return end
    run.i = run.i + 1
    local job = run.list[run.i]
    if not job then Finish() return end
    if run.stop then Finish(GetString(SI_FURYSARMORY_TM_STOP_REASON)) return end   -- names the first piece not made
    tokenSeq = tokenSeq + 1
    run.token = tokenSeq
    Hint(zo_strformat(GetString(SI_FURYSARMORY_TM_WORKING), run.i, #run.list, job.row.name))
    if job.kind == "retrait" then
        local bag, slot = job.row.item.bag, job.row.item.slot
        if Id64ToString(GetItemUniqueId(bag, slot)) ~= job.row.item.u then
            bag, slot = FindByUid(job.row.item.u)
        end
        if not bag then Finish(GetString(SI_FURYSARMORY_TM_MOVED)) return end
        job.bag, job.slot = bag, slot
        RequestItemTraitChange(bag, slot, job.row.d.tr)
    else
        job.before = BagUids()
        RequestItemReconstruction(job.o.piece, job.row.d.tr, job.row.q or job.o.min, job.o.cur)
    end
    Timeout(run.token)
end

local function OnRetrait(_, code)
    local job = run and run.list[run.i]
    if not job or job.kind ~= "retrait" then return end
    run.token = nil
    if code ~= RETRAIT_RESPONSE_SUCCESS then Finish(Clean(GetString("SI_RETRAITRESPONSE", code))) return end
    run.done = run.done + 1
    EnchantCheck(job.bag, job.slot, job.row.d)
    Next()
end

local function OnRebuild(_, code)
    local job = run and run.list[run.i]
    if not job or job.kind ~= "rebuild" then return end
    run.token = nil
    if code ~= RECONSTRUCT_RESPONSE_SUCCESS then Finish(Clean(GetString("SI_RECONSTRUCTRESPONSE", code))) return end
    run.done = run.done + 1
    -- the new piece: in the bag now, not there before, right set and slot
    zo_callLater(function()
        for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
            local link = GetItemLink(BAG_BACKPACK, slot)
            if link ~= "" and not job.before[Id64ToString(GetItemUniqueId(BAG_BACKPACK, slot))]
                and (select(6, GetItemLinkSetInfo(link, false))) == job.row.d.set and A.PieceFits(link, job.row.d.e) then
                EnchantCheck(BAG_BACKPACK, slot, job.row.d)
                break
            end
        end
        if run then Step() end
    end, 400)
end

function A.TransmuteGo()
    if run or not rows then return end
    local list = {}
    for _, row in ipairs(rows) do
        local o = Picked(row)
        if o then list[#list + 1] = { row = row, kind = o.kind, o = o } end
    end
    if #list == 0 then return end
    run = { list = list, i = 0, done = 0 }
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Run", EVENT_RETRAIT_RESPONSE, OnRetrait)
    EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Run", EVENT_RECONSTRUCT_RESPONSE, OnRebuild)
    Draw()
    Step()
end

------------------------------------------------------------------------------
-- Switches
------------------------------------------------------------------------------
function A.TransmuteOn() return A.IsOn() and A.SV().transmute == true end

local stationListening = false
local glyphCheckLater = false
function A.TransmuteListen()
    local on = A.TransmuteOn()
    if on ~= stationListening then
        stationListening = on
        if on then
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START, function()
                zo_callLater(function() A.ShowTransmute(true) end, 300)
            end)
        else
            EVENT_MANAGER:UnregisterForEvent(EVENT_NAME, EVENT_RETRAIT_STATION_INTERACT_START)
            A.HideTransmute()
        end
    end
    -- pieces still waiting for a glyph from before a reload
    -- 2026.12.22.05 (Q243 A3): at load the character's data is still packed; it is looked at a few
    -- seconds after arriving instead (unpacking it at load was a third of a second of the freeze)
    if A.IsOn() and A.CharAsleep() then
        if not glyphCheckLater then
            glyphCheckLater = true
            EVENT_MANAGER:RegisterForEvent(EVENT_NAME .. "Later", EVENT_PLAYER_ACTIVATED, function()
                EVENT_MANAGER:UnregisterForEvent(EVENT_NAME .. "Later", EVENT_PLAYER_ACTIVATED)
                zo_callLater(function() A.TransmuteListen() end, 5000)
            end)
        end
        return
    end
    if A.IsOn() and A.Char().glyphs then GlyphListen(true) else GlyphListen(false) end
end
