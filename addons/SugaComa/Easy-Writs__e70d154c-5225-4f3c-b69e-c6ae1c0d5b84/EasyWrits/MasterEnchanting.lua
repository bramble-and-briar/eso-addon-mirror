-- Glyph result and essence IDs match the local LibLazyCrafting reference table.
local glyphRunes = {
    [70] = { 10, 2 },
    [100] = { 10, 1 },
    [5364] = { 45839, 1 },
    [5365] = { 45839, 2 },
    [5366] = { 45842, 2 },
    [26580] = { 45831, 2 },
    [26581] = { 45834, 2 },
    [26582] = { 45832, 2 },
    [26583] = { 45835, 2 },
    [26586] = { 45837, 1 },
    [26587] = { 45837, 2 },
    [26588] = { 45833, 2 },
    [26589] = { 45836, 2 },
    [26591] = { 45843, 1 },
    [26841] = { 45841, 2 },
    [26844] = { 45840, 2 },
    [26845] = { 45842, 1 },
    [26847] = { 45841, 1 },
    [26848] = { 45838, 2 },
    [26849] = { 45838, 1 },
    [43570] = { 45840, 1 },
    [43573] = { 45831, 1 },
    [45867] = { 45833, 1 },
    [45868] = { 45832, 1 },
    [45869] = { 45834, 1 },
    [45870] = { 45835, 1 },
    [45871] = { 45836, 1 },
    [45872] = { 45849, 2 },
    [45873] = { 45849, 1 },
    [45874] = { 45846, 2 },
    [45875] = { 45846, 1 },
    [45883] = { 45847, 2 },
    [45884] = { 45848, 2 },
    [45885] = { 45847, 1 },
    [45886] = { 45848, 1 },
    [54484] = { 45843, 2 },
    [68343] = { 68342, 2 },
    [68344] = { 68342, 1 },
    [166046] = { 166045, 1 },
    [166047] = { 166045, 2 },
}

local potencyByTier = { [207] = { 64508, 64509, 150 }, [225] = { 68340, 68341, 160 } }
local aspects = { 45850, 45851, 45852, 45853, 45854 }

function EasyWritsEnchantPlan(link, required)
    local fields = { ZO_LinkHandler_ParseLink(link) }
    local id, tier, quality = tonumber(fields[10]), tonumber(fields[11]), tonumber(fields[12])
    local glyph, potency, aspect = glyphRunes[id], potencyByTier[tier], aspects[quality]
    if not glyph or not potency or not aspect then return nil, "The exact glyph or rune tier could not be identified." end
    local ids = { potency[glyph[2]], glyph[1], aspect }
    local plan = { id = id, yield = required, known = true, materials = {} }
    local slots = {}
    for index, rune in ipairs(ids) do
        local runeLink = string.format("|H1:item:%d:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", rune)
        local bagCount, _, craftCount = GetItemLinkStacks(runeLink)
        plan.materials[index] = { id = rune, name = GetItemLinkName(runeLink), need = required, have = bagCount + craftCount }
        if craftCount > 0 and GetItemId(BAG_VIRTUAL, rune) == rune then
            slots[index] = { BAG_VIRTUAL, rune }
        else
            for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
                if GetItemId(BAG_BACKPACK, slot) == rune and not IsItemPlayerLocked(BAG_BACKPACK, slot) then
                    slots[index] = { BAG_BACKPACK, slot }
                    break
                end
            end
        end
    end
    local p, e, a = slots[1], slots[2], slots[3]
    plan.canCraft = function()
        if not p or not e or not a then return false end
        local result = GetEnchantingResultingItemLink(p[1], p[2], e[1], e[2], a[1], a[2], LINK_STYLE_DEFAULT)
        if not result or result == "" or GetItemLinkItemId(result) ~= id
            or GetItemLinkFunctionalQuality(result) ~= quality
            or select(2, GetItemLinkGlyphMinLevels(result)) ~= potency[3] then return false end
        plan.result = result
        return GetMaxIterationsPossibleForEnchantingItem(p[1], p[2], e[1], e[2], a[1], a[2]) >= required
    end
    plan.craft = function() CraftEnchantingItem(p[1], p[2], e[1], e[2], a[1], a[2], required) end
    return plan
end
