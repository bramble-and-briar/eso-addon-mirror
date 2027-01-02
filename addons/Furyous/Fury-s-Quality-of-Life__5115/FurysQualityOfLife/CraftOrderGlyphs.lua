-- Fury's Quality of Life - Crafting order: glyphs ordered by themselves (g,slot,enchantment).
-- Which runes a glyph takes, and whether a finished glyph is the ordered one. CraftOrderQueue.lua makes them.
-- An order with glyphs also has: glyphs = { [n] = { potency, essence, aspect } }

local QOL = FurysQualityOfLife

local Glyphs = {}
QOL.CraftGlyphs = Glyphs

local GLYPH_TYPES = { [ITEMTYPE_GLYPH_ARMOR] = true, [ITEMTYPE_GLYPH_JEWELRY] = true, [ITEMTYPE_GLYPH_WEAPON] = true }

-- The three runes for an enchant id at this level and quality, and the link of the glyph they make
-- (nil when there is none).
function Glyphs.Runes(enchantId, isCP, level, quality)
    if not enchantId or enchantId == 0 then return nil end
    local essences, potencies, aspects = LibLazyCrafting.getGlyphInfo()
    local parity, essence, itemId
    for _, row in ipairs(essences) do
        if row[1] == enchantId then parity, essence, itemId = -1, row[9], row[3] end
        if row[2] == enchantId then parity, essence, itemId = 1, row[9], row[4] end
    end
    if not essence then return nil end
    local glyphLevel = LibLazyCrafting.closestGlyphLevel(isCP, level)
    local potency
    for _, row in ipairs(potencies) do
        if row[1] == parity and ((isCP and row.cp == glyphLevel) or (not isCP and row.lvl == glyphLevel)) then
            potency = row
        end
    end
    if not potency then return nil end
    -- the link's quality number goes up by 10 a quality from CP10 to CP70, else by 1
    local step = isCP and glyphLevel < 100 and 10 or 1
    local link = string.format("|H1:item:%d:%d:%d%s|h|h", itemId, potency[3] + (quality - 1) * step,
        potency[4], string.rep(":0", 18))
    return potency[2], essence, aspects[quality], link
end

-- A piece of the code, split at its commas -> { link, runes }, nil when it can't be read.
function Glyphs.Read(parts, order)
    local quality = tonumber(parts[4])
    if not quality or quality < 1 or quality > 5 then quality = order.quality end
    local potency, essence, aspect, link = Glyphs.Runes(tonumber(parts[3]), order.isCP, order.level, quality)
    return aspect and { link = link, runes = { potency, essence, aspect } }
end

function Glyphs.Is(link)
    return GLYPH_TYPES[GetItemLinkItemType(link)] == true
end

-- Is the finished glyph `have` the ordered glyph `want`?
function Glyphs.Same(want, have)
    if GetItemLinkItemId(want) ~= GetItemLinkItemId(have) then return false end
    if GetItemLinkFunctionalQuality(want) ~= GetItemLinkFunctionalQuality(have) then
        return false
    end
    local level, championPoints = GetItemLinkGlyphMinLevels(want)
    local haveLevel, haveChampionPoints = GetItemLinkGlyphMinLevels(have)
    return level == haveLevel and championPoints == haveChampionPoints
end

-- Only at an enchanting station. `lazy` = our LibLazyCrafting queue.
function Glyphs.CanMake(lazy, runes)
    local places = {}
    for _, itemId in ipairs(runes) do
        local bag, slot = lazy.findItemLocationById(itemId)
        if not bag then return false end
        places[#places + 1] = bag
        places[#places + 1] = slot
    end
    return GetMaxIterationsPossibleForEnchantingItem(unpack(places)) > 0
end
