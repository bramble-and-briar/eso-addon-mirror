-- Fury's Armory Toolset: help at a transmute station.
--   At a transmute station, a window lists every piece the loaded variation still needs that the
--   station can fix: a close match with the wrong trait (retrait or reconstruct) or a missing piece
--   (reconstruct from the Sticker Book). The cheaper way is picked; a retrait that costs more than
--   reconstructing is never picked for you. One click runs them one at a time.

local A = FurysArmory
A.transmuteInner = {}   -- what the Transmute files share
local I = A.transmuteInner

local function Clean(text) return zo_strformat("<<1>>", text or "") end
local GLYPH_EVENT = A.name .. "Glyphs"

-- Glyphs: the glyph item for each enchant (LibLazyCrafting's glyph ids, the same at every level)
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

-- The glyph item id for an enchant kind (the ESO-Hub export writes glyph ids)
function A.GlyphFor(kind)
    return kind and GLYPH[kind]
end

-- A piece by its unique id, worn or in the bag (the only places a glyph can go on).
local function FindByUid(u)
    for _, bag in ipairs({ BAG_WORN, BAG_BACKPACK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemLink(bag, slot) ~= "" and Id64ToString(GetItemUniqueId(bag, slot)) == u then
                return bag, slot
            end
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
        if link ~= "" and GetItemLinkItemId(link) == GLYPH[g.k] and (glyphCP or 0) >= pieceCP
                and CanItemTakeEnchantment(bag, slot, BAG_BACKPACK, s) then
            local q = GetItemLinkFunctionalQuality(link)
            local score = (q == g.q and 100 or 0) + q
            if not best or score > bestScore then best, bestScore = s, score end
        end
    end
    return best
end

-- Where a glyph for this enchant is: "bag", "bank" or nil.
-- MinCP = the piece's champion rank; a glyph below it doesn't count (FindGlyph never
-- uses one, so it used to stop the right glyph from being made)
local function GlyphFits(link, id, minCP)
    if link == "" or GetItemLinkItemId(link) ~= id then return false end
    local _, glyphCP = GetItemLinkGlyphMinLevels(link)
    return (glyphCP or 0) >= (minCP or 0)
end

local function GlyphWhere(kind, minCP)
    local id = GLYPH[kind]
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GlyphFits(GetItemLink(bag, slot), id, minCP) then
                return bag == BAG_BACKPACK and "bag" or "bank"
            end
        end
    end
    return nil
end

-- Is the piece anywhere a glyph can reach it again (worn, bag, bank)?
local function PieceKept(u)
    for _, bag in ipairs({ BAG_WORN, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }) do
        for slot = 0, GetBagSize(bag) - 1 do
            if GetItemLink(bag, slot) ~= "" and Id64ToString(GetItemUniqueId(bag, slot)) == u then
                return true
            end
        end
    end
    return false
end
local queued = {}
-- I.OnCrafted: below: a piece Fury's Armory Toolset asked for came out of the station
-- Every style you know may be used for crafted pieces; LibLazyCrafting picks the one you have the most
-- style stones for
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
    if not I.llc then
        I.llc = LibLazyCrafting:AddRequestingAddon("FurysArmory", true, function(...) if I.OnCrafted then I.OnCrafted(...) end end, nil,
            StyleTable)
    end
    return I.llc
end

-- Glyphs that no bag holds: made at the next enchanting table (LibLazyCrafting, when installed).
local bankTold = {}   -- pieces whose glyph in the bank was named this session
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

local function HasGlyph(bag, slot, g)
    return bag ~= nil and A.EnchantKind(GetItemLinkFinalEnchantId(GetItemLink(bag, slot))) == g.k
end

-- The game was asked to put a glyph on: chat says so once the piece has it. No answer after a few looks: the piece
-- keeps waiting for its glyph and the next one goes on.
local GLYPH_WAIT_MS, GLYPH_LOOKS = 700, 5
local glyphAsked, glyphRefused = false, {}   -- one is on its way (the run goes on after it); pieces without an answer
local function GlyphAnswer(g, look)
    zo_callLater(function()
        local bag, slot = FindByUid(g.u)
        if HasGlyph(bag, slot, g) then
            A.Msg(zo_strformat(GetString(SI_FURYSARMORY_TM_GLYPH_ON), KindName(g.k), Clean(GetItemLinkName(GetItemLink(bag, slot)))))
        elseif look < GLYPH_LOOKS then
            GlyphAnswer(g, look + 1)
            return
        else
            glyphRefused[g.u] = true
        end
        glyphAsked = false
        A.GlyphRun()
    end, GLYPH_WAIT_MS)
end

-- Puts glyphs on the pieces that wait for one, one at a time; queues the ones you don't have.
function A.GlyphRun()
    if not A.IsOn() or glyphAsked then return end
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
        local done = HasGlyph(bag, slot, g)
        local glyph = bag and not done and not glyphRefused[g.u] and FindGlyph(bag, slot, g)
        if not bag and not PieceKept(g.u) then
            -- Sold, deconstructed or given away: it no longer waits for a glyph
            table.remove(list, i)
        elseif done then
            table.remove(list, i)
        elseif glyph then
            glyphAsked = true
            EnchantItem(bag, slot, BAG_BACKPACK, glyph)
            GlyphAnswer(g, 1)
            return
        end
    end
    glyphRefused = {}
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

-- Worn pieces of an imported build whose enchant isn't the one the build wants, for any piece, not
-- only the ones just made. Returns rows { bag, slot, d, has }.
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
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSARMORY_ENCHANT_FIX_LINE), A.SlotName(f.slot), has,
            KindName(A.EnchantKind(f.d.en)))
    end
    return table.concat(lines, "\n")
end

-- Puts the build's glyphs on those pieces: yours first, the rest queued for an enchanting table.
function A.FixEnchants(list)
    for _, f in ipairs(list) do EnchantCheck(f.bag, f.slot, f.d) end
    A.GlyphRun()
end

I.Clean, I.GLYPH, I.KindName, I.FindByUid, I.GlyphWhere, I.queued = Clean, GLYPH, KindName, FindByUid, GlyphWhere, queued
I.Crafter, I.GlyphListen, I.EnchantCheck = Crafter, GlyphListen, EnchantCheck
