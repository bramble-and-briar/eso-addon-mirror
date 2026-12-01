local EASY_STYLE = 1
local NO_TRAIT = 1

local function MaterialSlots(visit)
    local function Visit(bag, slot)
        local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
        if link ~= "" then visit(bag, slot, link) end
    end
    local slot = GetNextVirtualBagSlotId(nil)
    while slot do
        Visit(BAG_VIRTUAL, slot)
        slot = GetNextVirtualBagSlotId(slot)
    end
    for index = 0, GetBagSize(BAG_BACKPACK) - 1 do Visit(BAG_BACKPACK, index) end
end

local function Provision(id, _, matches, tick)
    for list = 1, GetNumRecipeLists() do
        local _, count = GetRecipeListInfo(list)
        for recipe = 1, count do
            tick()
            local known, _, _, _, _, _, station, result = GetRecipeInfo(list, recipe)
            if known and station == CRAFTING_TYPE_PROVISIONING and result == id then
                local link = GetRecipeResultItemLink(list, recipe, LINK_STYLE_DEFAULT)
                if matches(link) and GetMaxIterationsPossibleForRecipe(list, recipe) > 0 then
                    return link, CraftProvisionerItem, { list, recipe, 1 }
                end
            end
        end
    end
end

local function Gear(_, _, matches, tick, craft)
    for pattern = 1, GetNumSmithingPatterns() do
        local _, _, _, materials, requiredTraits = GetSmithingPatternInfo(pattern)
        if requiredTraits == 0 then
            for material = 1, materials do
                tick()
                local _, _, amount = GetSmithingPatternMaterialItemInfo(pattern, material)
                if amount and amount > 0 then
                    local link = GetSmithingPatternResultLink(pattern, material, amount,
                        EASY_STYLE, NO_TRAIT, LINK_STYLE_DEFAULT)
                    if matches(link) then
                        for index = 1, GetNumValidItemStyles() do
                            local style = GetValidItemStyleId(index)
                            if craft == CRAFTING_TYPE_JEWELRYCRAFTING then style = EASY_STYLE end
                            local actual = GetSmithingPatternResultLink(pattern, material, amount,
                                style, NO_TRAIT, LINK_STYLE_DEFAULT)
                            if matches(actual) and GetMaxIterationsPossibleForSmithingItem(
                                pattern, material, amount, style, NO_TRAIT, false) > 0 then
                                return actual, CraftSmithingItem,
                                    { pattern, material, amount, style, NO_TRAIT, false, 1 }
                            end
                            if craft == CRAFTING_TYPE_JEWELRYCRAFTING then break end
                        end
                    end
                end
            end
        end
    end
end

local function Enchant(_, material, matches, tick)
    local potency, essence, aspect = {}, {}, {}
    MaterialSlots(function(bag, slot, link)
        tick()
        local kind = GetItemLinkItemType(link)
        local id = GetItemLinkItemId(link)
        local group
        if kind == ITEMTYPE_ENCHANTING_RUNE_POTENCY then
            group = potency
        elseif kind == ITEMTYPE_ENCHANTING_RUNE_ESSENCE then
            group = essence
        elseif kind == ITEMTYPE_ENCHANTING_RUNE_ASPECT and (id == material or id == 45850) then
            group = aspect
        end
        if group then group[#group + 1] = { bag, slot } end
    end)
    for _, p in ipairs(potency) do
        for _, e in ipairs(essence) do
            for _, a in ipairs(aspect) do
                tick()
                local link = GetEnchantingResultingItemLink(p[1], p[2], e[1], e[2], a[1], a[2], LINK_STYLE_DEFAULT)
                if matches(link) and GetMaxIterationsPossibleForEnchantingItem(
                    p[1], p[2], e[1], e[2], a[1], a[2]) > 0 then
                    return link, CraftEnchantingItem, { p[1], p[2], e[1], e[2], a[1], a[2], 1 }
                end
            end
        end
    end
end

local function Alchemy(id, material, matches, tick)
    local solvents, reagents, seen = {}, {}, {}
    MaterialSlots(function(bag, slot, link)
        tick()
        local kind = GetItemLinkItemType(link)
        if kind == ITEMTYPE_REAGENT then
            local reagent = GetItemLinkItemId(link)
            if not seen[reagent] then
                reagents[#reagents + 1] = { bag, slot }
                seen[reagent] = true
            end
        elseif (kind == ITEMTYPE_POTION_BASE or kind == ITEMTYPE_POISON_BASE)
            and IsAlchemySolventForItemAndMaterialId(bag, slot, id, material) then
            solvents[#solvents + 1] = { bag, slot }
        end
    end)
    for _, solvent in ipairs(solvents) do
        for first = 1, #reagents - 1 do
            local a = reagents[first]
            for second = first + 1, #reagents do
                tick()
                local b = reagents[second]
                local link = GetAlchemyResultingItemLink(solvent[1], solvent[2], a[1], a[2],
                    b[1], b[2], nil, nil, LINK_STYLE_DEFAULT)
                if matches(link) and GetMaxIterationsPossibleForAlchemyItem(
                    solvent[1], solvent[2], a[1], a[2], b[1], b[2], nil, nil) > 0 then
                    return link, CraftAlchemyItem,
                        { solvent[1], solvent[2], a[1], a[2], b[1], b[2], nil, nil, 1 }
                end
            end
        end
    end
end

local planners = {
    [CRAFTING_TYPE_PROVISIONING] = Provision,
    [CRAFTING_TYPE_ENCHANTING] = Enchant,
    [CRAFTING_TYPE_ALCHEMY] = Alchemy,
    [CRAFTING_TYPE_BLACKSMITHING] = Gear,
    [CRAFTING_TYPE_CLOTHIER] = Gear,
    [CRAFTING_TYPE_WOODWORKING] = Gear,
    [CRAFTING_TYPE_JEWELRYCRAFTING] = Gear,
}

function STZ_PrivateWritPlan(craft, id, material, matches, tick)
    return planners[craft](id, material, matches, tick, craft)
end

function STZ_PrivateWritSupportsCraft(craft)
    return planners[craft] ~= nil
end

