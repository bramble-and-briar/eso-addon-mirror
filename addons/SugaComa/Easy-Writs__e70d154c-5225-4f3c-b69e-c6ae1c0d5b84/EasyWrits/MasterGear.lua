local function AddMaterial(plan, link, need, have)
    if not link or link == "" then return false end
    local id = GetItemLinkItemId(link)
    if id <= 0 then return false end
    plan.materials[#plan.materials + 1] = { id = id, name = GetItemLinkName(link), need = need, have = have }
    return true
end

function EasyWritsGearPlan(link, craft)
    local data = { ZO_LinkHandler_ParseLink(link) }
    local template, quality, setId, trait, style =
        tonumber(data[10]), tonumber(data[12]), tonumber(data[13]), tonumber(data[14]), tonumber(data[15])
    if not template or not quality or not setId or setId <= 0 or not trait then return nil end
    if GetCraftingInteractionMode() == CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION then
        if not IsConsolidatedSmithingItemSetIdUnlocked(setId) then
            return nil, "Required set is not unlocked at this Grand Master Crafting Station."
        end
        if GetActiveConsolidatedSmithingItemSetId() ~= setId then
            return nil, "Select the writ's set at this Grand Master Crafting Station first."
        end
    end
    if not CanSpecificSmithingItemSetPatternBeCraftedHere(setId) then
        return nil, "Visit the required set station."
    end

    local ignoreStyle = DoesSmithingTypeIgnoreStyleItems(craft)
    if ignoreStyle then style = 1 end
    if not style then return nil end
    local traitIndex
    for index = 1, GetNumSmithingTraitItems() do
        if GetSmithingTraitItemInfo(index) == trait then traitIndex = index break end
    end
    if not traitIndex then return nil, "Required trait could not be resolved." end

    local materialIds = {}
    for pattern = 1, GetNumSmithingPatterns() do
        local _, _, _, slots = GetSmithingPatternInfo(pattern)
        for material = 1, slots do
            local _, _, _, _, _, _, _, _, _, _, level, isChampion = GetSmithingPatternMaterialItemInfo(pattern, material)
            if isChampion and level == 150 then
                local materialLink = GetSmithingPatternMaterialItemLink(pattern, material, LINK_STYLE_DEFAULT)
                local materialId = GetItemLinkItemId(materialLink)
                if materialId > 0 then materialIds[materialId] = true end
            end
        end
    end
    for materialId in pairs(materialIds) do
        local pattern, material, result = GetSmithingPatternInfoForItemSet(template, setId, materialId, trait)
        if pattern and pattern > 0 and material and material > 0 and result and result > 0 then
            local _, _, amount = GetSmithingPatternMaterialItemInfo(pattern, material)
            if amount and amount > 0 then
                local resultLink = GetSmithingPatternResultLink(pattern, material, amount, style, traitIndex, LINK_STYLE_DEFAULT)
                local function Matches(item)
                    return item and item ~= "" and GetItemLinkItemId(item) == result
                        and GetItemLinkRequiredChampionPoints(item) == 150
                        and select(6, GetItemLinkSetInfo(item, false)) == setId
                        and GetItemLinkTraitType(item) == trait
                        and (ignoreStyle or GetItemLinkItemStyle(item) == style)
                end
                if Matches(resultLink) then
                    local _, _, _, _, traitsRequired, traitsKnown = GetSmithingPatternInfo(pattern)
                    local knownStyle = ignoreStyle or IsSmithingStyleKnown(style, pattern)
                    local hasTrait = IsSmithingTraitKnownForPattern(pattern, trait)
                    local known = knownStyle and hasTrait and traitsKnown >= traitsRequired
                    local normalStyleCount = ignoreStyle and 0 or GetCurrentSmithingStyleItemCount(style)
                    local mimic = not ignoreStyle and normalStyleCount == 0
                    local plan = { id = result, result = resultLink, known = known, materials = {},
                        quality = quality, matches = Matches, boosters = {}, yield = 1 }
                    if not knownStyle then plan.reason = "Required motif or style is not learned."
                    elseif not hasTrait or traitsKnown < traitsRequired then plan.reason = "Required trait research is missing." end
                    local base = GetSmithingPatternMaterialItemLink(pattern, material, LINK_STYLE_DEFAULT)
                    local bag, bank, virtual = GetItemLinkStacks(base)
                    if not AddMaterial(plan, base, amount, bag + bank + virtual) then return nil end
                    if not AddMaterial(plan, GetSmithingTraitItemLink(traitIndex, LINK_STYLE_DEFAULT),
                        1, GetCurrentSmithingTraitItemCount(traitIndex)) then return nil end
                    if not ignoreStyle then
                        local materialStyle = mimic and GetUniversalStyleId() or style
                        if not AddMaterial(plan, GetItemStyleMaterialLink(materialStyle, LINK_STYLE_DEFAULT),
                            1, GetCurrentSmithingStyleItemCount(materialStyle)) then return nil end
                    end
                    local baseQuality = GetItemLinkFunctionalQuality(resultLink)
                    for index = 1, GetNumSmithingImprovementItems() do
                        local _, _, count, _, _, _, _, nextQuality = GetSmithingImprovementItemInfo(craft, index)
                        if nextQuality and nextQuality > baseQuality and nextQuality <= quality then
                            local need = GetSmithingGuaranteedImprovementItemAmount(craft, index)
                            if not need or need <= 0 or not AddMaterial(plan,
                                GetSmithingImprovementItemLink(craft, index, LINK_STYLE_DEFAULT), need, count) then return nil end
                            plan.boosters[nextQuality] = need
                        end
                    end
                    for nextQuality = baseQuality + 1, quality do
                        if not plan.boosters[nextQuality] then return nil, "Upgrade materials could not be verified." end
                    end
                    plan.canCraft = function()
                        return GetMaxIterationsPossibleForSmithingItem(pattern, material, amount, style, traitIndex, mimic) >= 1
                    end
                    plan.craft = function() CraftSmithingItem(pattern, material, amount, style, traitIndex, mimic, 1) end
                    return plan
                end
            end
        end
    end
    return nil, "The exact CP150 item could not be resolved at this station."
end

