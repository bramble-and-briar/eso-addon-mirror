-- Crafting order: the materials the pieces take, and why a station could not make a piece.

local QOL = FurysQualityOfLife
local Glyphs = QOL.CraftGlyphs
local I = QOL.orderInner

local Needs = {}
QOL.CraftNeeds = Needs

local ONLY_COUNT = "count"   -- reference of a request that is only read and taken back at once
local MAX_NAMED = 3          -- missing materials the panel's top line names

local function Add(total, need)
    for id, count in pairs(need) do total[id] = (total[id] or 0) + count end
end

local function Runes(gear)
    local potency, essence, aspect = Glyphs.Runes(gear.enchant, gear.isCP, gear.level, gear.quality)
    return aspect and { [potency] = 1, [essence] = 1, [aspect] = 1 } or {}
end

local function LooseRunes(runes)
    return { [runes[1]] = 1, [runes[2]] = 1, [runes[3]] = 1 }
end

local function GearMaterials(gear)
    local llc = I.Library()
    I.Quiet(true)
    local need = llc:getMatRequirements(I.Request(gear, false, ONLY_COUNT))
    llc:cancelItemByReference(ONLY_COUNT)
    I.Quiet(false)
    return need
end

-- What improving takes from the quality it has to the one it must get.
local function Tempers(row)
    local need, station = {}, row.gear.station
    for step = GetItemLinkFunctionalQuality(row.item.link), row.gear.quality - 1 do
        need[GetItemLinkItemId(GetSmithingImprovementItemLink(station, step, LINK_STYLE_DEFAULT))] =
            GetSmithingGuaranteedImprovementItemAmount(station, step)
    end
    return need
end

-- { name, need, have } for each material, A to Z. A basic style material has no id of its own.
local function Listed(total)
    local list = {}
    for id, need in pairs(total) do
        if id ~= LLC_FREE_STYLE_CHOICE then
            local link = LibLazyCrafting.getItemLinkFromItemId(id)
            local bag, bank, craftBag = GetItemLinkStacks(link)
            list[#list + 1] = { name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link)), need = need,
                have = bag + bank + craftBag }
        end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

-- New order pop-up: the materials under the pieces, in red where there are not enough.
function I.AddMaterials(lines, pieces)
    if not I.Ready() then return end
    local T, total = QOL.Theme, {}
    for _, piece in ipairs(pieces) do
        if piece.gear then
            Add(total, GearMaterials(piece.gear))
            Add(total, Runes(piece.gear))
        elseif piece.runes then
            Add(total, LooseRunes(piece.runes))
        end
    end
    if not next(total) then return end
    lines[#lines + 1] = ""
    lines[#lines + 1] = T.WARN:Colorize(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MATERIALS))
    for _, item in ipairs(Listed(total)) do
        local line = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MATERIAL), item.name, LibFury.Num(item.need),
            LibFury.Num(item.have))
        lines[#lines + 1] = item.have < item.need and T.BAD:Colorize(line) or line
    end
    if total[LLC_FREE_STYLE_CHOICE] then
        lines[#lines + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MATERIAL_STYLE), total[LLC_FREE_STYLE_CHOICE])
    end
end

-- Why a station could not make a piece

-- What this character lacks for a piece (nil = nothing the library knows of).
local function Lacks(row, reasons)
    local cant = reasons.missingKnowledge or {}
    local know = cant.knowledge or {}
    local name = I.PieceWords(row.order.links[row.piece])
    if cant.craftSkill then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT_SKILL), name)
    end
    if know.trait then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT_TRAIT), name)
    end
    if know.traitNumber then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT_TRAITS), name)
    end
    if know.style then
        return zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT_STYLE), name, GetItemStyleName(row.gear.style))
    end
end

-- The materials of one row that stayed in the queue, and what this character lacks for it.
local function Look(row, llc)
    if row.step == "improve" then return Tempers(row) end
    if row.step == "loose" then return LooseRunes(row.runes) end
    if row.step == "glyph" then return Runes(row.gear) end
    local request = llc:findItemByReference(row.reference)[1]
    if not request then return {} end
    local reasons = LibLazyCrafting.craftInteractionTables[row.station].getNonCraftableReasons(request)
    local materials = reasons.missingMats and reasons.missingMats.materials or {}
    return llc:getMatRequirements(request), Lacks(row, reasons), row.gear.style == 0 and materials.style
end

local WHY = { improve = SI_FURYSQUALITYOFLIFE_CRAFT_CANT_IMPROVE, glyph = SI_FURYSQUALITYOFLIFE_CRAFT_CANT_GLYPH,
    loose = SI_FURYSQUALITYOFLIFE_CRAFT_CANT_GLYPH, make = SI_FURYSQUALITYOFLIFE_CRAFT_CANT_OTHER }

-- The missing materials in words, nil when there are enough.
local function Short(total, noStyle)
    local words = {}
    for _, item in ipairs(Listed(total)) do
        if item.have < item.need then
            words[#words + 1] = LibFury.Num(item.need - item.have) .. " " .. item.name
        end
    end
    if noStyle then words[#words + 1] = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISS_STYLE) end
    if #words == 0 then return nil end
    local more = #words - MAX_NAMED
    if more > 0 then
        words[MAX_NAMED + 1] = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_HE_AND_MORE), more)
        return table.concat(words, ", ", 1, MAX_NAMED + 1)
    end
    return table.concat(words, ", ")
end

local function Reason(rows, llc)
    if not CheckInventorySpaceSilently(1) then
        return { title = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAG_FULL), text = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_BAG_FULL_TEXT) }
    end
    local total, noStyle = {}, false
    for _, row in ipairs(rows) do
        local need, lacks, style = Look(row, llc)
        if lacks then
            return { title = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT), text = lacks }
        end
        Add(total, need)
        noStyle = noStyle or style
    end
    local short = Short(total, noStyle)
    if short then
        return { title = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISS), short),
            text = zo_strformat(GetString(SI_FURYSQUALITYOFLIFE_CRAFT_MISS_TEXT), #rows) }
    end
    local row = rows[1]
    return { title = GetString(SI_FURYSQUALITYOFLIFE_CRAFT_CANT),
        text = zo_strformat(GetString(WHY[row.step]), I.PieceWords(row.order.links[row.piece])) }
end

-- Keeps the reason for each stop these rows belong to, until that station is opened again.
function Needs.Explain(rows, llc)
    local byStop = {}
    for _, row in ipairs(rows) do
        local key = I.StopKey(row)
        byStop[key] = byStop[key] or {}
        table.insert(byStop[key], row)
    end
    for key, stopRows in pairs(byStop) do I.stuck[key] = Reason(stopRows, llc) end
end
