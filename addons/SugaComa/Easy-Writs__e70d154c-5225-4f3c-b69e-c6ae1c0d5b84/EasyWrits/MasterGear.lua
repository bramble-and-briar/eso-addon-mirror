-- Base pattern order from the local LibLazyCrafting SmithingData.lua.
local basePatternByTemplate = {
    [18] = 2,
    [24] = 1,
    [26] = 5,
    [28] = 1,
    [29] = 7,
    [30] = 8,
    [31] = 6,
    [32] = 3,
    [34] = 4,
    [35] = 12,
    [37] = 9,
    [38] = 14,
    [39] = 15,
    [40] = 13,
    [41] = 10,
    [43] = 11,
    [44] = 11,
    [46] = 8,
    [47] = 13,
    [48] = 14,
    [49] = 12,
    [50] = 9,
    [52] = 10,
    [53] = 1,
    [56] = 2,
    [59] = 3,
    [62] = 7,
    [65] = 2,
    [67] = 6,
    [68] = 4,
    [69] = 5,
    [70] = 1,
    [71] = 6,
    [72] = 3,
    [73] = 4,
    [74] = 5,
    [75] = 2,
}
local setPatternOffset = {
    [CRAFTING_TYPE_BLACKSMITHING] = 14,
    [CRAFTING_TYPE_CLOTHIER] = 15,
    [CRAFTING_TYPE_WOODWORKING] = 6,
    [CRAFTING_TYPE_JEWELRYCRAFTING] = 2,
}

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
    if not template or not quality or not setId or setId <= 0 or not trait then
        return nil, "Could not read the item template, quality, set or trait from this sealed writ."
    end
    local setName = GetItemSetName(setId)
    if not setName or setName == "" then setName = "set #" .. setId end
    if GetCraftingInteractionMode() == CRAFTING_INTERACTION_MODE_CONSOLIDATED_STATION then
        if not IsConsolidatedSmithingItemSetIdUnlocked(setId) then
            return nil, setName .. " is not unlocked at this Grand Master Crafting Station."
        end
        if GetActiveConsolidatedSmithingItemSetId() ~= setId then
            for index = 1, GetNumConsolidatedSmithingSets() do
                if GetConsolidatedSmithingItemSetIdByIndex(index) == setId then
                    SetActiveConsolidatedSmithingSetByIndex(index)
                    break
                end
            end
            if GetActiveConsolidatedSmithingItemSetId() ~= setId then
                return nil, "The station did not activate " .. setName .. ". Check the station's set list."
            end
        end
    end
    if not CanSpecificSmithingItemSetPatternBeCraftedHere(setId) then
        return nil, "Use a station that can craft " .. setName .. "."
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
    local standardMaterials = {
        [CRAFTING_TYPE_BLACKSMITHING] = { 64489 },
        [CRAFTING_TYPE_CLOTHIER] = { 64504, 64506 },
        [CRAFTING_TYPE_WOODWORKING] = { 64502 },
        [CRAFTING_TYPE_JEWELRYCRAFTING] = { 135146 },
    }
    for _, id in ipairs(standardMaterials[craft] or {}) do materialIds[id] = true end
    local failure = "ESO did not return a pattern for the requested piece, set and material."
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
    local candidates = {}
    for materialId in pairs(materialIds) do
        local pattern, material, result = GetSmithingPatternInfoForItemSet(template, setId, materialId, trait)
        if pattern and pattern > 0 and material and material > 0 and result and result > 0 then
            candidates[#candidates + 1] = { pattern, material, result }
        end
    end

    local base, offset = basePatternByTemplate[template], setPatternOffset[craft]
    if base and offset and base + offset <= GetNumSmithingPatterns() then
        local pattern = base + offset
        local _, baseName = GetSmithingPatternInfo(base)
        local _, setBaseName, _, slots, traitsRequired, traitsKnown = GetSmithingPatternInfo(pattern)
        if baseName and baseName ~= "" and setBaseName == baseName then
            local blockers = {}
            if not IsSmithingTraitKnownForPattern(pattern, trait) then
                blockers[#blockers + 1] = "Research " .. GetString("SI_ITEMTRAITTYPE", trait) .. " for this piece."
            end
            if traitsKnown < traitsRequired then
                blockers[#blockers + 1] = string.format("%s needs %d more researched trait(s) on this piece.", setName, traitsRequired - traitsKnown)
            end
            if not ignoreStyle and not IsSmithingStyleKnown(style, pattern) then
                blockers[#blockers + 1] = "Learn " .. GetItemStyleName(style) .. " for this piece."
            end
            if #blockers > 0 then return nil, table.concat(blockers, " ") end
            if #candidates == 0 then
                for material = 1, slots do
                    local _, _, amount = GetSmithingPatternMaterialItemInfo(pattern, material)
                    if amount and amount > 0 then
                        local preview = GetSmithingPatternResultLink(
                            pattern, material, amount, style, traitIndex, LINK_STYLE_DEFAULT)
                        if preview and preview ~= "" and GetItemLinkRequiredChampionPoints(preview) == 150
                            and select(6, GetItemLinkSetInfo(preview, false)) == setId then
                            local result = GetItemLinkItemId(preview)
                            if result and result > 0 then candidates[#candidates + 1] = { pattern, material, result } end
                        end
                    end
                end
                if #candidates == 0 then
                    failure = "The piece was found, but ESO did not provide a CP150 preview for this set. Check the top material tier and active set."
                end
            end
        end
    end
    for _, candidate in ipairs(candidates) do
        local pattern, material, result = unpack(candidate)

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
                if not Matches(resultLink) then
                    if not resultLink or resultLink == "" then
                        failure = "ESO could not preview the item. Check that the required set, trait and style are available."
                    elseif GetItemLinkRequiredChampionPoints(resultLink) ~= 150 then
                        failure = "The available pattern preview is not CP150. Check the character has the top material tier unlocked."
                    elseif select(6, GetItemLinkSetInfo(resultLink, false)) ~= setId then
                        failure = "The preview is for a different set. Open Master Writs again after the station finishes changing sets."
                    elseif GetItemLinkTraitType(resultLink) ~= trait then
                        failure = "The preview has a different trait. Check this piece is researched for the requested trait."
                    elseif not ignoreStyle and GetItemLinkItemStyle(resultLink) ~= style then
                        failure = "The preview has a different style. Check the required motif for this piece."
                    else
                        failure = "The preview item ID does not match the writ pattern."
                    end
                else
                    local _, _, _, _, traitsRequired, traitsKnown = GetSmithingPatternInfo(pattern)
                    local knownStyle = ignoreStyle or IsSmithingStyleKnown(style, pattern)
                    local hasTrait = IsSmithingTraitKnownForPattern(pattern, trait)
                    local known = knownStyle and hasTrait and traitsKnown >= traitsRequired
                    local normalStyleCount = ignoreStyle and 0 or GetCurrentSmithingStyleItemCount(style)
                    local mimic = not ignoreStyle and normalStyleCount == 0
                    local plan = { id = result, result = resultLink, known = known, materials = {},
                        quality = quality, matches = Matches, boosters = {}, yield = 1 }
                    if not knownStyle then plan.reason = "Learn " .. GetItemStyleName(style) .. " for this piece."
                    elseif not hasTrait or traitsKnown < traitsRequired then plan.reason = "Required trait research is missing." end
                    local base = GetSmithingPatternMaterialItemLink(pattern, material, LINK_STYLE_DEFAULT)
                    local bag, _, virtual = GetItemLinkStacks(base)
                    if not AddMaterial(plan, base, amount, bag + virtual) then return nil end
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
                    local canCraft = GetMaxIterationsPossibleForSmithingItem(
                        pattern, material, amount, style, traitIndex, mimic) >= 1
                    plan.canCraft = function() return canCraft end
                    plan.craft = function() CraftSmithingItem(pattern, material, amount, style, traitIndex, mimic, 1) end
                    return plan
                end
            end
        end
    end
    return nil, setName .. " (CP150): " .. failure .. " Template " .. template .. "."
end

