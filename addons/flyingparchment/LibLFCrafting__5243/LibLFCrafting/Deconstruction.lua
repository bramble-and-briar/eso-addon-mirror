-- Copyright (C) 2026 flyingparchment
--
-- Permission to use, copy, modify, and/or distribute this software for any
-- purpose with or without fee is hereby granted.
--
-- THE SOFTWARE IS PROVIDED "AS IS" AND THE AUTHOR DISCLAIMS ALL WARRANTIES
-- WITH REGARD TO THIS SOFTWARE INCLUDING ALL IMPLIED WARRANTIES OF
-- MERCHANTABILITY AND FITNESS. IN NO EVENT SHALL THE AUTHOR BE LIABLE FOR
-- ANY SPECIAL, DIRECT, INDIRECT, OR CONSEQUENTIAL DAMAGES OR ANY DAMAGES
-- WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS, WHETHER IN AN
-- ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION, ARISING OUT OF
-- OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THIS SOFTWARE.

local catalogue = LibLFCrafting.Deconstruction
local shared = ZO_UniversalDeconstructionPanel_Shared

-- Return the assistant tab for a slot, or nil for an unsupported item type.
local function Category(bag, slot)
    local itemType = GetItemType(bag, slot)

    if itemType == ITEMTYPE_GLYPH_ARMOR or itemType == ITEMTYPE_GLYPH_WEAPON
        or itemType == ITEMTYPE_GLYPH_JEWELRY then return "enchantments" end

    for _, kind in ipairs({ GetItemFilterTypeInfo(bag, slot) }) do
        if kind == ITEMFILTERTYPE_JEWELRY then return "jewelry" end
        if kind == ITEMFILTERTYPE_WEAPONS then return "weapons" end
        if kind == ITEMFILTERTYPE_ARMOR then return "armor" end
    end
end

-- The external FCOIS checks specify the relevant panel even when the
-- assistant's current tab contains items from several crafting skills.
local function Protected(category, bag, slot)
    if not FCOIS then return false end

    local check = FCOIS.IsDeconstructionLocked

    if category == "enchantments" then
        check = FCOIS.IsEnchantingExtractionLocked or FCOIS.IsEnchantingLocked
    elseif category == "jewelry" then
        check = FCOIS.IsJewelryDeconstructionLocked or check
    end

    if not check then return true end

    local ok, locked = pcall(check, bag, slot)

    return not ok or locked ~= false
end

-- Return the eligible crafting type, using assistant rules when station is nil.
local function DeconstructionSkill(bag, slot, station)
    if station then
        if not IsItemPlayerLocked(bag, slot) and CanItemBeDeconstructed(bag, slot, station) then return station end

        return
    end

    -- The universal panel checks player locks and access to jewellery crafting.
    if not shared.IsDeconstructableBagItem(bag, slot) or not shared.DoesItemPassFilter(bag, slot) then return end

    for _, skill in ipairs(ZO_UNIVERSAL_DECONSTRUCTION_CRAFTING_TYPES) do
        if CanItemBeDeconstructed(bag, slot, skill) then return skill end
    end
end

-- Check lock, armoury and deconstruction restrictions for a glyph using
-- its current link. Callers still need to check station eligibility.
function catalogue.GlyphProtected(bag, slot, link)
    return IsItemPlayerLocked(bag, slot) or IsItemInArmory(bag, slot)
        or link == "" or IsItemLinkForcedNotDeconstructable(link) or Protected("enchantments", bag, slot)
end

-- Build a selection record only for an eligible, identifiable stack.
local function ReadSlot(bag, slot, station)
    local skill = DeconstructionSkill(bag, slot, station)
    if not skill or IsItemInArmory(bag, slot) then return end

    local category = Category(bag, slot)
    if not category or Protected(category, bag, slot) then return end

    local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
    local uid = GetItemUniqueId(bag, slot)
    local id = uid and Id64ToString(uid)
    local count = GetSlotStackSize(bag, slot)
    if not id or id == "0" or count < 1 or link == "" or IsItemLinkForcedNotDeconstructable(link) then return end

    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    local hasSet, set = GetItemLinkSetInfo(link, false)
    local trait = GetItemTrait(bag, slot)
    local info = GetItemTraitInformation(bag, slot)

    return {
        bag = bag, slot = slot, count = count, id = id,
        key = bag .. ":" .. slot, category = category, skill = skill,
        name = name, link = link, icon = GetItemLinkInfo(link),
        search = zo_strlower(name .. " " .. (hasSet and set or "")),
        quality = GetItemDisplayQuality(bag, slot),
        trait = trait == ITEM_TRAIT_TYPE_NONE and "No trait" or GetString("SI_ITEMTRAITTYPE", trait),
        info = info, intricate = info == ITEM_TRAIT_INFORMATION_INTRICATE,
    }
end

-- Return sorted, eligible backpack stacks. Pass true for bank to include
-- both banks. Supply a station crafting type or omit it for the assistant.
function catalogue.Scan(bank, station)
    local bags = { BAG_BACKPACK }
    if bank then bags = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK } end

    local items = {}

    for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, unpack(bags))) do
        local item = ReadSlot(data.bagId, data.slotIndex, station)

        if item then items[#items + 1] = item end
    end

    table.sort(items, function(a, b)
        if a.intricate ~= b.intricate then return a.intricate end

        local aOrnate, bOrnate = a.info == ITEM_TRAIT_INFORMATION_ORNATE, b.info == ITEM_TRAIT_INFORMATION_ORNATE

        if aOrnate ~= bOrnate then return bOrnate end
        if a.name ~= b.name then return a.name < b.name end
        if a.bag ~= b.bag then return a.bag < b.bag end

        return a.slot < b.slot
    end)

    return items
end

-- Filter Scan results by tab ("all" or a category) and lower-case search
-- text ("" for all). Optional fields are skill, quality, trait and quick
-- (trait information). Return visible rows and the intricate and ornate
-- counts before applying trait and quick.
function catalogue.Filter(items, filter)
    local visible, intricate, ornate = {}, 0, 0

    for _, item in ipairs(items) do
        if (filter.tab == "all" or filter.tab == item.category)
            and (not filter.skill or item.skill == filter.skill)
            and (not filter.quality or item.quality == filter.quality)
            and item.search:find(filter.search, 1, true) then
            if item.intricate then intricate = intricate + 1 end
            if item.info == ITEM_TRAIT_INFORMATION_ORNATE then ornate = ornate + 1 end

            if (not filter.trait or item.trait == filter.trait)
                and (not filter.quick or item.info == filter.quick) then
                visible[#visible + 1] = item
            end
        end
    end

    return { visible = visible, intricate = intricate, ornate = ornate }
end

-- A bag and slot locate an item but cannot identify it. Never transfer a
-- selection to a replacement, even when both items have identical links.
function catalogue.Same(a, b)
    return b and a.key == b.key and a.id == b.id and a.link == b.link and a.count == b.count
end

-- Check ESO's separate limits on source slots and total items in a batch.
function catalogue.Fits(slots, quantity)
    return slots <= MAX_ITEM_SLOTS_PER_DECONSTRUCTION and quantity <= MAX_ITERATIONS_PER_DECONSTRUCTION
end

-- Pass the previous selection keyed by item.key, or {} initially. Return
-- the surviving map, ordered plan, item count, banked count and length of
-- the largest visible prefix that fits one batch. Hidden rows lose selection.
function catalogue.Selection(visible, previous)
    local selected, plan = {}, {}
    local quantity, banked, limit, total = 0, 0, 0, 0

    for i, item in ipairs(visible) do
        total = total + item.count

        if catalogue.Fits(i, total) then limit = i end

        if catalogue.Same(item, previous[item.key]) then
            selected[item.key] = item
            plan[#plan + 1] = item
            quantity = quantity + item.count

            if item.bag ~= BAG_BACKPACK then banked = banked + item.count end
        end
    end

    return {
        selected = selected, plan = plan, quantity = quantity, banked = banked, limit = limit,
    }
end

-- Only a single normal backpack item other than a glyph can skip review.
function catalogue.NeedsConfirmation(plan)
    local first = plan[1]

    return #plan ~= 1 or first.category == "enchantments" or first.bag ~= BAG_BACKPACK
        or LibLFCrafting.NeedsConfirmation(first.count, first.quality)
end

-- Recheck every stack and both batch limits immediately before Send.
-- Use the same bank flag and station crafting type as Scan.
function catalogue.Validate(items, bank, station)
    local quantity, seen = 0, {}
    if #items == 0 or #items > MAX_ITEM_SLOTS_PER_DECONSTRUCTION then return false end

    for _, item in ipairs(items) do
        local bag = item.bag
        if not item.key or seen[item.key] then return false end

        seen[item.key] = true

        if bag ~= BAG_BACKPACK and not (bank and (bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK)) then
            return false
        end

        local current = ReadSlot(bag, item.slot, station)
        if not catalogue.Same(item, current) then return false end

        quantity = quantity + item.count
    end

    return quantity <= MAX_ITERATIONS_PER_DECONSTRUCTION
end

-- Validate at the point of use. Never submit stale or protected stacks.
function catalogue.Send(items, bank, station)
    if not catalogue.Validate(items, bank, station) then return false end

    return LibLFCrafting.Crafting.SendDeconstructMessage(items)
end
