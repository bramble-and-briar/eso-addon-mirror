-- Fury's Quality of Life - Crafting order: glyphs ordered by themselves (g,slot,enchantment).
-- Lazy Set Crafter takes no glyphs, so they go into our own queue of LibLazyCrafting, which makes
-- them at an enchanting station.
-- An order with glyphs also has: glyphs = { [n] = { potency, essence, aspect } }, made = { [n] = true },
-- account

local QOL = FurysQualityOfLife

local Glyphs = {}
QOL.CraftGlyphs = Glyphs

local NAME = QOL.name .. "CraftGlyphs"
local GLYPH_TYPES = { [ITEMTYPE_GLYPH_ARMOR] = true, [ITEMTYPE_GLYPH_JEWELRY] = true, [ITEMTYPE_GLYPH_WEAPON] = true }

local lazy             -- our LibLazyCrafting queue, made when a glyph is first needed
local waiting = {}     -- its reference -> { order, piece }
local lastReference = 0
local told = {}        -- orders whose missing runes or skill were named since login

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
    if GetItemLinkFunctionalQuality(want) ~= GetItemLinkFunctionalQuality(have) then return false end
    local level, championPoints = GetItemLinkGlyphMinLevels(want)
    local haveLevel, haveChampionPoints = GetItemLinkGlyphMinLevels(have)
    return level == haveLevel and championPoints == haveChampionPoints
end

-- The numbers of an order's glyphs that are neither made nor mailed.
local function ToMake(order)
    local list = {}
    if order.done or not order.glyphs or order.account ~= GetDisplayName() then return list end
    local made = order.made or {}
    for i = 1, #order.links do
        if order.glyphs[i] and not order.sent[i] and not made[i] then
            list[#list + 1] = i
        end
    end
    return list
end

local function CanMake(runes)
    local places = {}
    for _, itemId in ipairs(runes) do
        local bag, slot = lazy.findItemLocationById(itemId)
        if not bag then return false end
        places[#places + 1] = bag
        places[#places + 1] = slot
    end
    return GetMaxIterationsPossibleForEnchantingItem(unpack(places)) > 0
end

local function OnLibraryEvent(event, _, result)
    local glyph = event == LLC_CRAFT_SUCCESS and waiting[result.reference]
    if not glyph then return end
    glyph.order.made = glyph.order.made or {}
    glyph.order.made[glyph.piece] = true
end

-- Our requests must not stay first in line when they can't be made: other addons' glyphs wait behind.
local function StopMaking()
    lazy:SetAllAutoCraft(false)
end

-- Adds an order's glyphs that can be made now to `ready`; a chat line names the others once.
local function Sort(order, share, ready)
    local cant = 0
    for _, piece in ipairs(ToMake(order)) do
        if not share[piece] and CanMake(order.glyphs[piece]) then
            ready[#ready + 1] = { order = order, piece = piece }
        elseif not share[piece] then
            cant = cant + 1
        end
    end
    if cant > 0 and not told[order] then
        told[order] = true
        QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_GLYPHS_CANT), order.name, cant))
    end
end

-- Fills the queue anew. Each request added at the station starts the work, so what can be made is
-- looked up for all of them first.
local function OnStation(_, station)
    if station ~= CRAFTING_TYPE_ENCHANTING or not LibLazyCrafting then return end
    lazy = lazy or LibLazyCrafting:AddRequestingAddon(NAME, false, OnLibraryEvent)
    lazy:cancelItem(CRAFTING_TYPE_ENCHANTING)
    waiting = {}
    local shares, ready = QOL.CraftShareOut(), {}
    for _, order in ipairs(QOL.SV().craftOrders) do Sort(order, shares[order], ready) end
    for _, glyph in ipairs(ready) do
        lastReference = lastReference + 1
        waiting[lastReference] = glyph
        local runes = glyph.order.glyphs[glyph.piece]
        lazy:CraftEnchantingItemId(runes[1], runes[2], runes[3], true, lastReference)
    end
end

-- Listens for the enchanting station only while an open order has glyphs to make.
function Glyphs.Watch()
    local needed = false
    for _, order in ipairs(QOL.SV().craftOrders or {}) do
        if #ToMake(order) > 0 then needed = true end
    end
    if needed then
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT, OnStation)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT, function()
            if not lazy then return end
            StopMaking()
            Glyphs.Watch()
        end)
        EVENT_MANAGER:RegisterForEvent(NAME, EVENT_CRAFT_FAILED, function()
            if lazy then StopMaking() end
        end)
    else
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_END_CRAFTING_STATION_INTERACT)
        EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_CRAFT_FAILED)
    end
end

-- An order was taken, or its pieces are wanted once more.
function Glyphs.Queue(order)
    order.made = nil
    local count = #ToMake(order)
    if count == 0 then return end
    told[order] = nil
    QOL.Msg(zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_GLYPHS_ADDED), order.name, count))
    Glyphs.Watch()
end
