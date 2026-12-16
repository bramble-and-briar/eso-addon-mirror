-- BSD Zero Clause License
--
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

local catalogue = {}
LFRuneCrafterCatalogue = catalogue

catalogue.types = {
    { id = 0, label = "All", icon = "EsoUI/Art/Inventory/inventory_tabIcon_all_up.dds" },
    { id = ITEMTYPE_GLYPH_ARMOR, label = "Armor", icon = "EsoUI/Art/Inventory/inventory_tabIcon_armor_up.dds" },
    { id = ITEMTYPE_GLYPH_WEAPON, label = "Weapon", icon = "EsoUI/Art/Inventory/inventory_tabIcon_weapons_up.dds" },
    { id = ITEMTYPE_GLYPH_JEWELRY, label = "Jewelry", icon = "EsoUI/Art/Crafting/jewelry_tabIcon_icon_up.dds" },
}

-- Item IDs are needed to browse combinations even while a rune is missing.
-- Potency entries contain the additive rune, subtractive rune and passive rank.
-- The named fields encode the glyph link's level and quality when ESO cannot
-- resolve a result from inventory slots.
catalogue.levels = {
    { "CP 160", 68341, 68340, 10, linkLevel = 50, linkBase = 365 },
    { "CP 150", 64509, 64508, 10, linkLevel = 50, linkBase = 307 },
    { "CP 100", 45816, 45830, 9, linkLevel = 50, linkBase = 271 },
    { "CP 70", 45815, 45829, 8, linkLevel = 50, linkBase = 121, qualityStep = 10 },
    { "CP 50", 45814, 45828, 7, linkLevel = 50, linkBase = 119, qualityStep = 10 },
    { "CP 30", 45813, 45827, 6, linkLevel = 50, linkBase = 117, qualityStep = 10 },
    { "CP 10", 45812, 45826, 5, linkLevel = 50, linkBase = 115, qualityStep = 10 },
    { "Level 40–50", 45811, 45825, 5, linkLevel = 45, linkBase = 19 },
    { "Level 35–45", 45810, 45824, 4, linkLevel = 40, linkBase = 19 },
    { "Level 30–40", 45809, 45823, 4, linkLevel = 35, linkBase = 19 },
    { "Level 25–35", 45808, 45822, 3, linkLevel = 30, linkBase = 19 },
    { "Level 20–30", 45807, 45821, 3, linkLevel = 25, linkBase = 19 },
    { "Level 15–25", 45806, 45820, 2, linkLevel = 20, linkBase = 19 },
    { "Level 10–20", 45857, 45819, 2, linkLevel = 15, linkBase = 19 },
    { "Level 5–15", 45856, 45818, 1, linkLevel = 10, linkBase = 19 },
    { "Level 1–10", 45855, 45817, 1, linkLevel = 5, linkBase = 19 },
}

catalogue.qualities = {
    { ITEM_QUALITY_NORMAL, 45850, 0 },
    { ITEM_QUALITY_MAGIC, 45851, 1 },
    { ITEM_QUALITY_ARCANE, 45852, 2 },
    { ITEM_QUALITY_ARTIFACT, 45853, 3 },
    { ITEM_QUALITY_LEGENDARY, 45854, 4 },
}

catalogue.runeLabels = { "Potency", "Essence", "Aspect" }
local runePrompts = { "Choose a Potency rune", "Choose an Essence rune", "Choose an Aspect rune" }
local runeSlots = {
    [ITEMTYPE_ENCHANTING_RUNE_POTENCY] = 1,
    [ITEMTYPE_ENCHANTING_RUNE_ESSENCE] = 2,
    [ITEMTYPE_ENCHANTING_RUNE_ASPECT] = 3,
}

-- Each row pairs an additive and subtractive glyph with their shared essence.
catalogue.glyphPairs = {
    { 45831, 26580, 43573 },  -- Oko
    { 45832, 26582, 45868 },  -- Makko
    { 45833, 26588, 45867 },  -- Deni
    { 45834, 26581, 45869 },  -- Okoma
    { 45835, 26583, 45870 },  -- Makkoma
    { 45836, 26589, 45871 },  -- Denima
    { 45837, 26587, 26586 },  -- Kuoko
    { 45838, 26848, 26849 },  -- Rakeipa
    { 45839, 5365, 5364 },    -- Dekeipa
    { 45840, 26844, 43570 },  -- Meip
    { 45841, 26841, 26847 },  -- Haoko
    { 45842, 5366, 26845 },   -- Deteri
    { 45843, 54484, 26591 },  -- Okori
    { 45846, 45874, 45875 },  -- Oru
    { 45847, 45883, 45885 },  -- Taderi
    { 45848, 45884, 45886 },  -- Makderi
    { 45849, 45872, 45873 },  -- Kaderi
    { 68342, 68343, 68344 },  -- Hakeijo
    { 166045, 166047, 166046 }, -- Indeko
}

local typeLabels = {}
for _, info in ipairs(catalogue.types) do
    if info.id ~= 0 then
        typeLabels[info.id] = info.label
    end
end

local itemLinks = {}
local itemNames = {}
-- The item payload has 21 fields: item ID, subtype, level, and 18 more fields.
local itemLinkFormat = "|H1:item:%d:%d:%d" .. string.rep(":0", 18) .. "|h|h"

local function ItemLink(itemId)
    if not itemLinks[itemId] then
        itemLinks[itemId] = string.format(itemLinkFormat, itemId, 0, 0)
    end
    return itemLinks[itemId]
end

function catalogue.FallbackGlyphLink(itemId, level, qualityIndex)
    local subtype = level.linkBase + qualityIndex * (level.qualityStep or 1)
    return string.format(itemLinkFormat, itemId, subtype, level.linkLevel)
end

local function Name(link)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
end

local function ItemName(itemId)
    if not itemNames[itemId] then
        itemNames[itemId] = Name(ItemLink(itemId))
    end
    return itemNames[itemId]
end

local function IsEnchantingLocked(bag, slot, operation)
    -- Older FCOIS releases expose only the combined enchanting check.
    local check = FCOIS and (FCOIS[operation] or FCOIS.IsEnchantingLocked)
    return check and check(bag, slot) or false
end

local function IsCreationLocked(bag, slot)
    return IsItemPlayerLocked(bag, slot) or IsEnchantingLocked(bag, slot, "IsEnchantingCreationLocked")
end

local function IsExtractionLocked(bag, slot, link)
    return IsItemPlayerLocked(bag, slot)
        or IsItemLinkForcedNotDeconstructable(link)
        or IsEnchantingLocked(bag, slot, "IsEnchantingExtractionLocked")
end

local function Sort(entries, availableFirst, runeSort)
    table.sort(entries, function(a, b)
        if availableFirst and (a.available > 0) ~= (b.available > 0) then
            return a.available > 0
        end
        if runeSort == "level" and a.levelIndex ~= b.levelIndex then
            -- Inventory can contain a potency rune whose tier is not yet catalogued.
            return (a.levelIndex or math.huge) < (b.levelIndex or math.huge)
        elseif runeSort == "quality" and a.quality ~= b.quality then
            return (a.quality or 0) > (b.quality or 0)
        end
        if a.name == b.name then
            return a.key < b.key
        end
        return a.name < b.name
    end)
    return entries
end

function catalogue.ScanRunes(wanted)
    local runes = {}
    local slots = SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL)
    for _, entry in pairs(slots) do
        local bag, slot = entry.bagId, entry.slotIndex
        local itemId = GetItemId(bag, slot)
        if not wanted or wanted[itemId] then
            local runeSlot = runeSlots[GetItemType(bag, slot)]
            if runeSlot then
                local count = GetSlotStackSize(bag, slot)
                local locked = IsCreationLocked(bag, slot)
                local previous = runes[itemId]
                -- Writ batches can use a different unlocked stack on each request.
                local usable = (previous and previous.usable or 0) + (locked and 0 or count)
                -- Keep a protected stack for previews if every copy is protected.
                if count > 0 and (not previous or (previous.locked and not locked)
                    or (previous.locked == locked and count > previous.count)) then
                    local _, _, _, potencyRank, aspectRank = GetItemCraftingInfo(bag, slot)
                    runes[itemId] = {
                        bag = bag, slot = slot, count = count, runeSlot = runeSlot, locked = locked,
                        requiredRank = runeSlot == 3 and aspectRank or (runeSlot == 1 and potencyRank or nil),
                    }
                end
                if runes[itemId] then runes[itemId].usable = usable end
            end
        end
    end
    return runes
end

function catalogue.ExtractionGlyphs()
    local groups, extractions = {}, {}
    local slots = SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK)
    for _, entry in pairs(slots) do
        local bag, slot = entry.bagId, entry.slotIndex
        local itemType, count = GetItemType(bag, slot), GetSlotStackSize(bag, slot)
        if typeLabels[itemType] and count > 0 then
            local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
            local locked = IsExtractionLocked(bag, slot, link)
            local banked = bag == BAG_BANK or bag == BAG_SUBSCRIBER_BANK
            local source = banked and ":bank" or ":backpack"
            local key = link .. source .. (locked and ":locked" or ":eligible")
            local glyph = groups[key]
            if not glyph then
                glyph = {
                    key = key, name = Name(link), link = link, icon = GetItemLinkInfo(link),
                    quality = GetItemLinkFunctionalQuality(link), type = itemType, count = 0,
                    crafted = IsItemLinkCrafted(link), locked = locked, banked = banked, locations = {},
                    subtitle = typeLabels[itemType],
                }
                groups[key] = glyph
                extractions[#extractions + 1] = glyph
            end
            glyph.count = glyph.count + count
            if not locked then
                local id = GetItemUniqueId(bag, slot)
                glyph.locations[#glyph.locations + 1] = {
                    bag = bag, slot = slot, count = count, id = id and Id64ToString(id),
                }
            end
        end
    end
    for _, glyph in ipairs(extractions) do
        table.sort(glyph.locations, function(a, b)
            if a.bag == b.bag then
                return a.slot < b.slot
            end
            return a.bag < b.bag
        end)
    end
    return Sort(extractions)
end

local function RuneMaterial(itemId, location, quality)
    local link = location and GetItemLink(location.bag, location.slot, LINK_STYLE_DEFAULT) or ItemLink(itemId)
    return {
        id = itemId, name = Name(link), link = link, icon = GetItemLinkInfo(link),
        quality = quality or GetItemLinkDisplayQuality(link),
        available = location and location.usable or 0, needed = 1, stackCount = location and location.count,
    }
end

local function EnchantingResult(p, e, a, limits)
    if not (p and e and a) then
        return nil, 0, false
    end
    local link = GetEnchantingResultingItemLink(p.bag, p.slot, e.bag, e.slot, a.bag, a.slot, LINK_STYLE_DEFAULT)
    if link == "" then
        link = nil
    end
    local discovery = not AreAllEnchantingRunesKnown(p.bag, p.slot, e.bag, e.slot, a.bag, a.slot)
    for _, location in ipairs({ p, e, a }) do
        if location.locked then
            limits[#limits + 1] = "Protected " .. ItemName(GetItemId(location.bag, location.slot))
        end
    end
    if #limits > 0 then
        return link, 0, discovery
    end
    local maximum, reason = GetMaxIterationsPossibleForEnchantingItem(p.bag, p.slot, e.bag, e.slot, a.bag, a.slot)
    if maximum == 0 and reason then
        limits[#limits + 1] = GetString("SI_TRADESKILLRESULT", reason)
    elseif discovery then
        maximum = math.min(maximum, 1)
    end
    -- A request names one concrete stack for each rune. Never spill into another stack.
    local stackLimit = math.min(p.count, e.count, a.count)
    if stackLimit < maximum then
        maximum, reason = stackLimit, nil
    end
    return link, maximum, discovery, { p.bag, p.slot, e.bag, e.slot, a.bag, a.slot }, reason
end

local function RuneRequirement(slot, rank, potencyRank, aspectRank, location)
    rank = (location and location.requiredRank) or rank
    if slot == 1 and rank > potencyRank then
        return "Requires Potency Improvement " .. rank
    elseif slot == 3 and rank > aspectRank then
        return "Requires Aspect Improvement " .. rank
    end
end

function catalogue.Runes(inventory, wanted, potencySort, aspectSort)
    local lists, byId = { {}, {}, {} }, {}
    local potencyRank = GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_LEVEL)
    local aspectRank = GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_RARITY_LEVEL)

    local function Add(id, slot, rank, quality, description, levelIndex)
        if wanted and not wanted[id] then
            return
        end
        local rune = RuneMaterial(id, inventory[id], quality)
        if rune.name == "" then
            return
        end
        local known, translation = GetItemLinkEnchantingRuneName(rune.link)
        rune.id, rune.runeSlot, rune.key = id, slot, "rune:" .. id
        rune.levelIndex = levelIndex
        rune.known = known == true
        rune.discoveryText = rune.known and "Discovered" or "Undiscovered"
        rune.effect = rune.known and translation or nil
        rune.requirement = RuneRequirement(slot, rank, potencyRank, aspectRank, inventory[id])
        rune.subtitle = rune.discoveryText
        local context = rune.requirement or description or rune.effect
        if context and context ~= "" then
            rune.subtitle = rune.subtitle .. " · " .. context
        end
        lists[slot][#lists[slot] + 1] = rune
        byId[id] = rune
    end

    for index, level in ipairs(catalogue.levels) do
        Add(level[2], 1, level[4], nil, level[1] .. " · Additive", index)
        Add(level[3], 1, level[4], nil, level[1] .. " · Subtractive", index)
    end
    for _, pair in ipairs(catalogue.glyphPairs) do
        Add(pair[1], 2, 0)
    end
    for _, aspect in ipairs(catalogue.qualities) do
        Add(aspect[2], 3, aspect[3], aspect[1], GetString("SI_ITEMQUALITY", aspect[1]))
    end
    -- Inventory can contain runes added after the built-in catalogue.
    for id, location in pairs(inventory) do
        if not byId[id] then
            Add(id, location.runeSlot, 0)
        end
    end
    Sort(lists[1], true, potencySort)
    Sort(lists[2], true)
    Sort(lists[3], true, aspectSort)
    return lists, byId
end

function catalogue.RuneCombination(picks, byId, inventory)
    local entry = {
        name = "Rune combination", subtitle = "Choose one rune of each type.",
        materials = {}, roles = catalogue.runeLabels, limits = {}, maximum = 0,
    }
    local complete = true
    for slot, prompt in ipairs(runePrompts) do
        local rune = byId[picks[slot]]
        if rune then
            entry.materials[slot] = rune
            if not rune.stackCount then
                entry.limits[#entry.limits + 1] = "Missing " .. rune.name
            end
            if rune.requirement then
                entry.limits[#entry.limits + 1] = rune.requirement
            end
        else
            entry.materials[slot] = { name = prompt, placeholder = true }
            complete = false
        end
    end
    if not complete then
        entry.limits[#entry.limits + 1] = "Select a rune for each slot."
        return entry
    end

    entry.key = "combination:" .. table.concat(picks, ":")
    entry.link, entry.maximum, entry.discovery, entry.runeArguments, entry.limitReason = EnchantingResult(
        inventory[picks[1]], inventory[picks[2]], inventory[picks[3]], entry.limits)
    if entry.link then
        entry.name = Name(entry.link)
        entry.icon = GetItemLinkInfo(entry.link)
        entry.quality = GetItemLinkDisplayQuality(entry.link)
        local _, _, effect = GetItemLinkEnchantInfo(entry.link)
        entry.effect = effect
    elseif entry.discovery then
        entry.name = "Undiscovered glyph"
    end
    entry.subtitle = nil
    return entry
end

function catalogue.Glyphs(levelIndex, qualityIndex, runes)
    local level, quality = catalogue.levels[levelIndex], catalogue.qualities[qualityIndex]
    local potencyRank = GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_LEVEL)
    local aspectRank = GetNonCombatBonus(NON_COMBAT_BONUS_ENCHANTING_RARITY_LEVEL)
    local entries, materials = {}, {}

    local function Material(itemId, runeQuality)
        if not materials[itemId] then
            materials[itemId] = RuneMaterial(itemId, runes[itemId], runeQuality)
        end
        return materials[itemId]
    end

    for _, pair in ipairs(catalogue.glyphPairs) do
        local essence = pair[1]
        for polarity = 1, 2 do
            local result, potency, aspect = pair[polarity + 1], level[polarity + 1], quality[2]
            local templateLink = ItemLink(result)
            local itemType = GetItemLinkItemType(templateLink)
            if typeLabels[itemType] then
                local required = { Material(potency), Material(essence), Material(aspect, quality[1]) }
                local limits = {}
                limits[#limits + 1] = RuneRequirement(1, level[4], potencyRank, aspectRank, runes[potency])
                limits[#limits + 1] = RuneRequirement(3, quality[3], potencyRank, aspectRank, runes[aspect])
                for _, material in ipairs(required) do
                    if not material.stackCount then
                        limits[#limits + 1] = "Missing " .. material.name
                    end
                end

                local link, maximum, discovery, runeArguments, limitReason =
                    EnchantingResult(runes[potency], runes[essence], runes[aspect], limits)
                link = link or catalogue.FallbackGlyphLink(result, level, qualityIndex)
                local _, _, effect = GetItemLinkEnchantInfo(link)
                entries[#entries + 1] = {
                    key = string.format("glyph:%d:%d:%d", result, potency, aspect),
                    glyphId = result,
                    name = ItemName(result), title = Name(link),
                    subtitle = typeLabels[itemType], type = itemType, link = link,
                    icon = GetItemLinkInfo(link), quality = quality[1], effect = effect,
                    materials = required, roles = catalogue.runeLabels,
                    maximum = maximum, limits = limits, discovery = discovery, runeArguments = runeArguments, limitReason = limitReason,
                }
            end
        end
    end
    return Sort(entries)
end

-- Recipes share ingredients. Check each relevant stack once per refresh,
-- using the cached item type to skip unrelated slots before querying ESO.
local function RefreshFurnitureStock(entries)
    local types, stock = entries.types, entries.stock
    if not next(stock) then return end
    for _, item in pairs(stock) do
        item.count = GetCurrentRecipeIngredientCount(item.list, item.index, item.ingredient)
        item.available = 0
    end
    for _, bag in ipairs({ BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL }) do
        for slot, data in pairs(SHARED_INVENTORY:GetOrCreateBagCache(bag)) do
            if types[data.itemType] then
                local item = stock[GetItemId(bag, slot)]
                if item and item.available < item.count and not IsCreationLocked(bag, slot) then
                    item.available = math.min(item.count, item.available + GetSlotStackSize(bag, slot))
                end
            end
        end
    end
end

local function RefreshFurniture(entry)
    local list, index = entry.recipeList, entry.recipeIndex
    local limits, materialLimit = {}, math.huge
    for _, material in ipairs(entry.materials) do
        local item = material.stock
        material.available = item.available
        if material.available < material.needed then
            limits[#limits + 1] = (item.count >= material.needed and "Protected " or "Missing ") .. material.name
        elseif material.available < item.count then
            materialLimit = math.min(materialLimit, math.floor(material.available / material.needed))
        end
    end
    for _, skill in ipairs(entry.skills) do
        if GetNonCombatBonus(skill.bonus) < skill.rank then
            limits[#limits + 1] = string.format("Requires %s passive rank %d", skill.name, skill.rank)
        end
    end
    if entry.qualityRank > GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL) then
        limits[#limits + 1] = "Requires Recipe Quality " .. entry.qualityRank
    end
    entry.maximum, entry.limits, entry.limitReason = 0, limits, nil
    if #limits == 0 then
        local maximum, reason = GetMaxIterationsPossibleForRecipe(list, index)
        -- ESO chooses the actual stacks for a furnishing. We can limit
        -- the quantity to unlocked stock but cannot specify the slots.
        if materialLimit < maximum then maximum, reason = materialLimit, nil end
        entry.maximum, entry.limitReason = maximum, reason
        if maximum == 0 and reason then
            limits[#limits + 1] = GetString("SI_TRADESKILLRESULT", reason)
        end
    end
    return entry
end

local function FurnitureRecipe(entries, list, index)
    local known, _, numIngredients, _, qualityRank = GetRecipeInfo(list, index)
    if not known then
        return nil
    end
    local link = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
    local materials, skills, labels = {}, {}, {}
    for ingredient = 1, numIngredients do
        local name, icon, needed = GetRecipeIngredientItemInfo(list, index, ingredient)
        local ingredientLink = GetRecipeIngredientItemLink(list, index, ingredient, LINK_STYLE_DEFAULT)
        local id = GetItemLinkItemId(ingredientLink)
        if not entries.stock[id] then
            entries.types[GetItemLinkItemType(ingredientLink)] = true
            entries.stock[id] = { list = list, index = index, ingredient = ingredient }
        end
        materials[ingredient] = {
            name = zo_strformat(SI_TOOLTIP_ITEM_NAME, name), icon = icon, needed = needed,
            link = ingredientLink, stock = entries.stock[id],
        }
    end
    for requirement = 1, GetNumRecipeTradeskillRequirements(list, index) do
        local skill, rank = GetRecipeTradeskillRequirement(list, index, requirement)
        local name = GetCraftingSkillName(skill)
        labels[requirement] = string.format("%s %d", name, rank)
        skills[requirement] = { name = name, rank = rank, bonus = GetNonCombatBonusLevelTypeForTradeskillType(skill) }
    end
    return {
        key = "furniture:" .. GetItemLinkItemId(link),
        name = Name(link), subtitle = "Known praxis", icon = GetItemLinkInfo(link),
        quality = GetItemLinkFunctionalQuality(link), link = link,
        materials = materials, skills = skills, qualityRank = qualityRank or 0, recipeList = list, recipeIndex = index,
        effect = #labels > 0 and ("Requires " .. table.concat(labels, " · ")) or nil,
    }
end

function catalogue.FurnitureRecipe(list, index)
    local entries = { types = {}, stock = {} }
    local entry = FurnitureRecipe(entries, list, index)
    if not entry then return end
    RefreshFurnitureStock(entries)
    return RefreshFurniture(entry)
end

function catalogue.Furniture(previous)
    local entries = previous or { types = {}, stock = {} }
    if not previous then
        for list = 1, GetNumRecipeLists() do
            local index = GetNextKnownRecipeForCraftingStation(list, CRAFTING_TYPE_ENCHANTING)
            while index and index > 0 do
                entries[#entries + 1] = FurnitureRecipe(entries, list, index)
                index = GetNextKnownRecipeForCraftingStation(list, CRAFTING_TYPE_ENCHANTING, index)
            end
        end
        Sort(entries)
    end
    RefreshFurnitureStock(entries)
    for _, entry in ipairs(entries) do RefreshFurniture(entry) end
    return entries
end
