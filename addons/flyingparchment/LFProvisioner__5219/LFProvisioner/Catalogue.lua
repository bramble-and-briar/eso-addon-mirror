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

LFProvisioner = {}
local catalogue = LFProvisioner

-- Fallback for abilities LibFoodDrinkBuff doesn't know yet.
-- Uppercase is maximum, lowercase is recovery.
local families = {
    [SPECIALIZED_ITEMTYPE_FOOD_MEAT] = "H",
    [SPECIALIZED_ITEMTYPE_FOOD_FRUIT] = "M",
    [SPECIALIZED_ITEMTYPE_FOOD_VEGETABLE] = "S",
    [SPECIALIZED_ITEMTYPE_FOOD_SAVOURY] = "HM",
    [SPECIALIZED_ITEMTYPE_FOOD_RAGOUT] = "HS",
    [SPECIALIZED_ITEMTYPE_FOOD_ENTREMET] = "MS",
    [SPECIALIZED_ITEMTYPE_FOOD_GOURMET] = "HMS",
    [SPECIALIZED_ITEMTYPE_DRINK_ALCOHOLIC] = "h",
    [SPECIALIZED_ITEMTYPE_DRINK_TEA] = "m",
    [SPECIALIZED_ITEMTYPE_DRINK_TONIC] = "s",
    [SPECIALIZED_ITEMTYPE_DRINK_LIQUEUR] = "hm",
    [SPECIALIZED_ITEMTYPE_DRINK_TINCTURE] = "hs",
    [SPECIALIZED_ITEMTYPE_DRINK_CORDIAL_TEA] = "ms",
    [SPECIALIZED_ITEMTYPE_DRINK_DISTILLATE] = "hms",
}

catalogue.effects = {
    { "H", "Health", "Max Health", "HP", LFDB_BUFF_TYPE_MAX_HEALTH },
    { "M", "Magicka", "Max Magicka", "Mag", LFDB_BUFF_TYPE_MAX_MAGICKA },
    { "S", "Stamina", "Max Stamina", "Stam", LFDB_BUFF_TYPE_MAX_STAMINA },
    { "h", "Health", "Health Recovery", "HP rec", LFDB_BUFF_TYPE_REGEN_HEALTH },
    { "m", "Magicka", "Magicka Recovery", "Mag rec", LFDB_BUFF_TYPE_REGEN_MAGICKA },
    { "s", "Stamina", "Stamina Recovery", "Stam rec", LFDB_BUFF_TYPE_REGEN_STAMINA },
}

function catalogue.Describe(abilityId, family, description)
    local text = description:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", ""):gsub("%s+", " ")
    local lower = text:lower():gsub("maximum ", "max ")
    -- The library classifies buffs, while the recipe determines the Food/Drink tab.
    local mask = LibFoodDrinkBuff:GetBuffTypeInfos(abilityId)
    local known = families[family]
    local keys, labels = "", {}
    for _, effect in ipairs(catalogue.effects) do
        local key, phrase = effect[1], effect[3]:lower()
        local _, last = lower:find(phrase, 1, true)
        local matches
        if mask and mask ~= LFDB_BUFF_TYPE_NONE then
            matches = BitAnd(mask, effect[5]) ~= 0
        elseif known then
            matches = known:find(key, 1, true)
        else
            matches = last
        end
        if matches then
            keys = keys .. key
            local value = last and lower:sub(last + 1):match("^ by ([%d,]+)")
            if value then value = value:gsub(",$", "") end
            labels[#labels + 1] = effect[4] .. (value and " +" .. value or "")
        end
    end
    return keys, table.concat(labels, "   "), text
end

local function Format(name)
    return zo_strformat(SI_TOOLTIP_ITEM_NAME, name)
end

local function ReadRecipe(recipe)
    local list, index = recipe.recipeListIndex, recipe.recipeIndex
    local link = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
    local id = recipe.resultItemId
    local kind = recipe.specialIngredientType
    local entry = {
        id = id, key = tostring(id), list = list, index = index, link = link,
        name = Format(GetItemLinkName(link)), icon = recipe.iconFile,
        quality = recipe.displayQuality, category = Format(recipe.recipeListName),
        furniture = kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING,
        recipe = recipe,
        kind = kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING and "Drink" or "Food",
        ingredients = {}, skills = recipe.tradeskillsLevelReqs, rank = recipe.qualityReq,
        effects = "", summary = "", description = "", level = 0, levelText = "",
    }
    local search = { entry.name, Format(recipe.name) }
    for i = 1, recipe.numIngredients do
        local name, icon, needed = GetRecipeIngredientItemInfo(list, index, i)
        entry.ingredients[i] = {
            name = Format(name), icon = icon, needed = needed,
            link = GetRecipeIngredientItemLink(list, index, i, LINK_STYLE_DEFAULT),
        }
        search[#search + 1] = Format(name)
    end
    entry.search = zo_strlower(table.concat(search, "\n"))
    if not entry.furniture then
        local _, family = GetItemLinkItemType(link)
        local abilityId = GetItemLinkOnUseAbilityId(link)
        local _, _, description = GetItemLinkOnUseAbilityInfo(link)
        entry.effects, entry.summary, entry.description = catalogue.Describe(abilityId, family, description or "")
        local cp = GetItemLinkRequiredChampionPoints(link)
        local level = GetItemLinkRequiredLevel(link)
        entry.level = cp > 0 and 50 + cp or level
        entry.levelText = cp > 0 and "CP " .. cp or (level > 1 and "Lv " .. level or "Any level")
    else
        local requirements = {}
        for skill, rank in pairs(entry.skills) do
            requirements[#requirements + 1] = GetCraftingSkillName(skill) .. " " .. rank
        end
        table.sort(requirements)
        entry.description = table.concat(requirements, " · ")
    end
    return entry
end

-- Keep our UI state and scroll list bookkeeping off the shared ESO records.
function catalogue.Build()
    local entries, categories = {}, {}
    for _, group in pairs(PROVISIONER_MANAGER:GetRecipeListData(CRAFTING_TYPE_PROVISIONING)) do
        for _, recipe in ipairs(group.recipes) do
            local entry = ReadRecipe(recipe)
            entries[#entries + 1] = entry
            if not entry.furniture then categories[entry.category] = true end
        end
    end
    local names = {}
    for name in pairs(categories) do names[#names + 1] = name end
    table.sort(names)
    return entries, names
end

function catalogue.Refresh(entry)
    local problems = {}
    for skill, rank in pairs(entry.skills) do
        if GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(skill)) < rank then
            problems[#problems + 1] = GetCraftingSkillName(skill) .. " rank " .. rank
        end
    end
    if entry.rank > GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL) then
        problems[#problems + 1] = "Recipe Quality " .. entry.rank
    end
    local max, reason = GetMaxIterationsPossibleForRecipe(entry.list, entry.index)
    entry.maximum = #problems == 0 and max or 0
    entry.problem = #problems > 0 and "Requires " .. table.concat(problems, ", ")
        or (max == 0 and reason and GetString("SI_TRADESKILLRESULT", reason) or "")
end

-- The stock quest pins only include unmet conditions. We also need the
-- other recipe in a partly completed writ, since it may need a top-up.
function catalogue.SelectedWrit()
    local advisor = CRAFT_ADVISOR_MANAGER
    local quest = advisor.questMasterList[advisor.selectedMasterListIndex]
    if not quest then return end
    local remaining = {}
    for _, condition in ipairs(quest.conditionData) do
        if condition.craftingType == CRAFTING_TYPE_PROVISIONING then
            local _, current, target = GetJournalQuestConditionInfo(quest.questIndex,
                QUEST_MAIN_STEP_INDEX, condition.conditionIndex)
            if target > 0 then
                remaining[condition.itemId] = math.max(0, target - current)
            end
        end
    end
    if next(remaining) then
        return {
            id = GetJournalQuestId(quest.questIndex), remaining = remaining,
            master = quest.conditionData[1].isMasterWrit,
        }
    end
end

local STACK_TARGET = 200

function catalogue.WritAmounts(entry, remaining)
    local backpack, bank = GetItemLinkStacks(entry.link)
    local owned = backpack + bank
    local yield = GetRecipeResultQuantity(entry.list, entry.index, 1)
    if yield <= 0 then return end
    local function batch(deficit)
        local crafts = math.max(0, math.ceil(deficit / yield))
        return { count = crafts, items = crafts * yield }
    end
    return { owned = owned, remaining = remaining, writ = batch(remaining), topUp = batch(STACK_TARGET - owned) }
end

-- Keep the full review even when a shortage prevents submitting it.
-- An ingredient shared by both recipes should only appear once.
local function AddIngredients(plan, materials, entry, count)
    for i, ingredient in ipairs(entry.ingredients) do
        local id = GetItemLinkItemId(ingredient.link)
        local row = materials[id]
        if not row then
            row = {
                name = ingredient.name, icon = ingredient.icon, link = ingredient.link,
                needed = 0, owned = GetCurrentRecipeIngredientCount(entry.list, entry.index, i),
            }
            materials[id] = row
            plan.ingredients[#plan.ingredients + 1] = row
        end
        row.needed = row.needed + count * ingredient.needed
        if row.needed > row.owned then
            plan.problem = "Not enough " .. row.name .. "."
        end
    end
end

function catalogue.WritPlan(writ, visible, kind)
    local plan = {
        kind = kind, jobs = {}, results = {}, ingredients = {}, total = 0, crafts = 0,
    }
    if not writ then
        plan.problem = "No provisioning writ selected."
        return plan
    end
    plan.questId = writ.id
    local seen, materials = {}, {}
    for _, entry in ipairs(visible) do
        local amounts = entry.amounts
        if amounts and not seen[entry.id] then
            seen[entry.id] = true
            local batch = amounts[kind]
            plan.results[#plan.results + 1] = {
                name = entry.name, icon = entry.icon, link = entry.link, quality = entry.quality,
                owned = amounts.owned, after = amounts.owned + batch.items,
            }
            if batch.count > 0 then
                AddIngredients(plan, materials, entry, batch.count)
                if entry.maximum < batch.count and not plan.problem then
                    plan.problem = entry.problem ~= "" and entry.problem or "Cannot make enough " .. entry.name .. "."
                end
                local job = { entry = entry, count = batch.count, items = batch.items }
                -- Finish satisfied conditions before the last craft advances the quest.
                if amounts.remaining == 0 then table.insert(plan.jobs, 1, job)
                else plan.jobs[#plan.jobs + 1] = job end
                plan.total = plan.total + batch.items
                plan.crafts = plan.crafts + batch.count
            end
        end
    end
    for id, remaining in pairs(writ.remaining) do
        if not seen[id] and (kind == "topUp" or remaining > 0) then
            plan.problem = "A required recipe is unavailable."
        end
    end
    return plan
end

function catalogue.Matches(entry, filter)
    if filter.mode == "Writs" then
        return entry.writ or entry.amounts ~= nil
    elseif filter.mode == "Furniture" then
        if not entry.furniture then return false end
    else
        if entry.furniture or (filter.kind ~= "All" and filter.kind ~= entry.kind)
            or (filter.category and filter.category ~= entry.category)
            or (filter.quality and filter.quality ~= entry.quality)
            or (filter.level and entry.level > filter.level) then
            return false
        end
        local count = 0
        for key in pairs(filter.effects) do
            if not entry.effects:find(key, 1, true) then return false end
            count = count + 1
        end
        if filter.exact and count > 0 and #entry.effects ~= count then return false end
    end
    return (not filter.favourites or entry.favourite)
        and (not filter.craftable or entry.maximum > 0)
        and entry.search:find(filter.search, 1, true) ~= nil
end

function catalogue.Sort(entries, order)
    table.sort(entries, function(a, b)
        if order == "Level" and a.level ~= b.level then return a.level > b.level end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
end
