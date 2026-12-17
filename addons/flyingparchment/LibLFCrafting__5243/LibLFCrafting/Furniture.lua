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

local furniture = {}
LibLFCrafting.Furniture = furniture

local function Format(name)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

-- Keep ESO's recipe records free of our per-window state and scroll list data.
-- All stations use the same list names and display qualities as the stock UI.
local function ReadRecipe(entries, recipe)
    local list, index = recipe.recipeListIndex, recipe.recipeIndex
    local link = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
    local entry = {
        id = recipe.resultItemId, recipeList = list, recipeIndex = index,
        name = Format(GetItemLinkName(link)), category = Format(recipe.recipeListName),
        icon = GetItemLinkInfo(link), link = link, quality = recipe.displayQuality,
        materials = {}, skills = {}, qualityRank = recipe.qualityReq or 0,
    }

    local terms = { entry.name, entry.category, Format(recipe.name) }

    for i = 1, recipe.numIngredients do
        local name, icon, needed = GetRecipeIngredientItemInfo(list, index, i)
        local ingredient = GetRecipeIngredientItemLink(list, index, i, LINK_STYLE_DEFAULT)
        local id = GetItemLinkItemId(ingredient)

        if not entries.stock[id] then
            entries.stock[id] = { list = list, index = index, ingredient = i }

            if entries.locked then entries.types[GetItemLinkItemType(ingredient)] = true end
        end

        entry.materials[i] = {
            id = id, name = Format(name), icon = icon, needed = needed,
            link = ingredient, stock = entries.stock[id],
        }
        terms[#terms + 1] = entry.materials[i].name
    end

    local labels = {}

    for skill, rank in pairs(recipe.tradeskillsLevelReqs) do
        local name = GetCraftingSkillName(skill)

        labels[#labels + 1] = name .. " " .. rank
        entry.skills[#entry.skills + 1] = { name = name, rank = rank,
            bonus = GetNonCombatBonusLevelTypeForTradeskillType(skill) }
    end

    if entry.qualityRank > 0 then labels[#labels + 1] = "Recipe Quality " .. entry.qualityRank end

    table.sort(labels)
    entry.requirements = table.concat(labels, " · ")
    terms[#terms + 1] = entry.requirements
    entry.search = zo_strlower(table.concat(terms, " "))

    return entry
end

-- Return the known furnishing designs for this crafting type, with sorted
-- categories and shared ingredient records. Call Refresh before displaying
-- counts. Optional locked(bag, slot) excludes protected stock from the limit.
function furniture.Build(skill, locked)
    local entries = { skill = skill, locked = locked, types = {}, stock = {}, categories = {} }
    local seen = {}

    for _, group in pairs(PROVISIONER_MANAGER:GetRecipeListData(skill)) do
        for _, recipe in ipairs(group.recipes) do
            if recipe.specialIngredientType == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then
                local entry = ReadRecipe(entries, recipe)
                entries[#entries + 1] = entry

                if not seen[entry.category] then
                    entries.categories[#entries.categories + 1] = entry.category
                    seen[entry.category] = true
                end
            end
        end
    end

    table.sort(entries.categories)

    table.sort(entries, function(a, b)
        if a.name == b.name then return a.id < b.id end

        return a.name < b.name
    end)

    return entries
end

-- Count common ingredients only once. ESO picks the actual stacks, so a
-- protection callback can cap the quantity but cannot dictate which slots go.
local function RefreshStock(entries, stock)
    for _, item in pairs(stock) do
        item.count = GetCurrentRecipeIngredientCount(item.list, item.index, item.ingredient)
        item.available = entries.locked and 0 or item.count
    end

    if not entries.locked or not next(stock) then return end

    -- Process pending transfers before checking which stacks are usable.
    local function IngredientType(data) return entries.types[data.itemType] end

    local slots = SHARED_INVENTORY:GenerateFullSlotData(IngredientType,
        BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK, BAG_VIRTUAL)

    for _, data in ipairs(slots) do
        local bag, slot = data.bagId, data.slotIndex
        local item = stock[GetItemId(bag, slot)]

        if item and item.available < item.count and not entries.locked(bag, slot) then
            item.available = math.min(item.count, item.available + GetSlotStackSize(bag, slot))
        end
    end
end

-- Update the entry's maximum batch, missing requirements and limiting
-- ESO result from refreshed ingredient counts and current passives.
local function RefreshEntry(entry)
    local limits, materialLimit = {}, math.huge

    for _, material in ipairs(entry.materials) do
        local item = material.stock
        material.available = item.available

        if item.available < material.needed then
            limits[#limits + 1] = (item.count >= material.needed and "Protected " or "Missing ") .. material.name
        end

        materialLimit = math.min(materialLimit, math.floor(item.available / material.needed))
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
        local maximum, reason = GetMaxIterationsPossibleForRecipe(entry.recipeList, entry.recipeIndex)

        if materialLimit < maximum then maximum, reason = materialLimit, nil end

        entry.maximum, entry.limitReason = maximum, reason

        if maximum == 0 then
            limits[1] = reason and GetString("SI_TRADESKILLRESULT", reason) or "Cannot craft this design."
        end
    end
end

-- Refresh stock and craft limits in place and return the same catalogue.
function furniture.Refresh(entries)
    RefreshStock(entries, entries.stock)

    for _, entry in ipairs(entries) do RefreshEntry(entry) end

    return entries
end

-- Test a refreshed entry against lower-case filter.search ("" for all)
-- and optional category, quality, favourites and craftable filters.
-- Set entry.favourite from the host's saved preferences first.
function furniture.Matches(entry, filter)
    return (not filter.category or entry.category == filter.category)
        and (not filter.quality or entry.quality == filter.quality)
        and (not filter.favourites or entry.favourite)
        and (not filter.craftable or entry.maximum > 0)
        and entry.search:find(filter.search, 1, true) ~= nil
end

-- Return whether count copies can still be made. Recheck recipe identity
-- and costs before updating this entry's stock and limits in place. Use
-- its own ingredient indices in case a shared source recipe has moved.
function furniture.Validate(entries, entry, count)
    local list, index = entry.recipeList, entry.recipeIndex
    local known, _, n, _, rank, kind, skill, id = GetRecipeInfo(list, index)

    if not known or (rank or 0) ~= entry.qualityRank or skill ~= entries.skill or id ~= entry.id or n ~= #entry.materials
        or kind ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING
        or GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT) ~= entry.link then return false end

    local stock = {}

    for i, m in ipairs(entry.materials) do
        if GetRecipeIngredientItemLink(list, index, i, LINK_STYLE_DEFAULT) ~= m.link
            or GetRecipeIngredientRequiredQuantity(list, index, i) ~= m.needed then return false end

        stock[m.id] = { list = list, index = index, ingredient = i }
    end

    RefreshStock(entries, stock)

    for _, m in ipairs(entry.materials) do
        local current = stock[m.id]
        m.stock.count, m.stock.available = current.count, current.available
    end

    RefreshEntry(entry)

    return count > 0 and count <= entry.maximum
end
