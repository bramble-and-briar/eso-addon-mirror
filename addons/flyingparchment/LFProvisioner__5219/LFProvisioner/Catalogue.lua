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

catalogue.foodBuff = LibLFCrafting.Integration and LibLFCrafting.Integration("LFProvisioner", "LibFoodDrinkBuff", {
    method = true,
    message = "LFProvisioner couldn't read food and drink effects from the third-party library LibFoodDrinkBuff. "
        .. "It will use recipe categories and descriptions instead. Effect filters may miss some recipes.",
    validate = function(mask)
        if type(mask) ~= "number" or mask < 0 or mask % 1 ~= 0 then return "Invalid buff mask" end
    end,
})

local function BuffMask(abilityId)
    if catalogue.foodBuff then return catalogue.foodBuff:Call("GetBuffTypeInfos", abilityId) end

    return LibFoodDrinkBuff:GetBuffTypeInfos(abilityId)
end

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

-- A single amount can cover several stats, e.g. "Max Magicka and
-- Max Stamina by 4105". Only follow a list of recognised stat names.
local function EffectValue(text, last)
    local value = text:match("^ by (%d[%d,]*)", last + 1)
    if value then return (value:gsub(",$", "")) end

    local start = text:match("^,? and ()", last + 1) or text:match("^, ()", last + 1)
    if not start then return end

    for _, effect in ipairs(catalogue.effects) do
        local _, finish = text:find("^" .. effect[3]:lower(), start)
        if finish then return EffectValue(text, finish) end
    end
end

function catalogue.Describe(abilityId, family, description)
    local text = description:gsub("|[cC]%x%x%x%x%x%x", ""):gsub("|[rR]", ""):gsub("%s+", " ")
    local lower = text:lower():gsub("maximum ", "max ")
    -- The library classifies buffs, while the recipe determines the Food/Drink tab.
    local mask = BuffMask(abilityId)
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
            local value = last and EffectValue(lower, last)
            labels[#labels + 1] = effect[4] .. (value and " +" .. value or "")
        end
    end
    return keys, table.concat(labels, " · "), text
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
    -- Supplies appear under All and their own category on API 101052.
    -- Only consumables have a Food/Drink filter, buffs and a use level.
    if kind ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_SUPPLIES then
        entry.kind = kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING and "Drink" or "Food"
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
    local entries, categories, byResult = {}, {}, {}
    for _, group in pairs(PROVISIONER_MANAGER:GetRecipeListData(CRAFTING_TYPE_PROVISIONING)) do
        for _, recipe in ipairs(group.recipes) do
            if recipe.specialIngredientType ~= PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING then
                local entry = ReadRecipe(recipe)
                entries[#entries + 1] = entry
                local recipes = byResult[entry.id] or {}
                recipes[#recipes + 1] = entry
                byResult[entry.id] = recipes
                categories[entry.category] = true
            end
        end
    end
    local names = {}
    for name in pairs(categories) do names[#names + 1] = name end
    table.sort(names)
    return entries, names, byResult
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

-- The HUD is also visible away from a cooking fire, before the station
-- catalogue exists. Resolve the result directly, even for unlearnt recipes.
function catalogue.WritRequirement(quest, condition)
    local id = GetQuestConditionItemInfo(quest, QUEST_MAIN_STEP_INDEX, condition)
    if not id or id <= 0 then return end
    local skill, list, index = GetRecipeInfoFromItemId(id)
    if skill ~= CRAFTING_TYPE_PROVISIONING or not list or not index then return end
    local link = GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT)
    if not link or link == "" or GetItemLinkItemId(link) ~= id then return end
    local backpack, bank = GetItemLinkStacks(link)
    return Format(GetItemLinkName(link)), backpack, bank
end

-- The advisor can drop a writ before the last craft animation finishes,
-- or keep the previous step's recipes after the journal moves to delivery.
-- Read both items from the journal, including any already made for a top-up.
function catalogue.DailyProgress(index)
    if not IsValidQuestIndex(index) or GetJournalQuestRepeatType(index) ~= QUEST_REPEAT_DAILY then return end
    local progress = LibLFCrafting.DailyWrits.Read(index)
    local questType = progress.questType
    if questType ~= QUEST_TYPE_CRAFTING and questType ~= QUEST_TYPE_HOLIDAY_EVENT then return end
    local writ = { index = index, id = GetJournalQuestId(index), questType = questType,
        remaining = {}, ready = progress.crafted }
    for _, item in ipairs(progress.items) do
        local id = GetQuestConditionItemInfo(index, QUEST_MAIN_STEP_INDEX, item.condition)
        if not id or id <= 0 then return end
        writ.remaining[id] = progress.ending and 0 or item.required - item.count
    end
    if writ.ready or next(writ.remaining) then return writ end
end

-- Use the same journal conditions as the sealed list and inventory ticks.
function catalogue.AcceptedProgress(index)
    local writ
    for _, order in ipairs(LibLFCrafting.MasterWrits.Accepted(CRAFTING_TYPE_PROVISIONING)) do
        if order.item and order.item > 0 and (not index or order.questIndex == index) then
            if not writ then
                writ = { index = order.questIndex, id = GetJournalQuestId(order.questIndex), remaining = {}, master = true }
            end
            if order.questIndex == writ.index then
                writ.remaining[order.item] = math.max(0, order.needed - order.current)
            end
        end
    end
    return writ
end

-- The advisor can be pointing at the other tab or another profession.
function catalogue.JournalWrit(master)
    if master then return catalogue.AcceptedProgress() end
    local index = LibLFCrafting.DailyWrits.Find(CRAFTING_TYPE_PROVISIONING, true)
    if index then return catalogue.DailyProgress(index) end
end

-- ESO exposes the stack limit on bag slots. Use the provisioning food
-- and drink limit until we can read a stack of this particular result.
catalogue.defaultStackSize = 100

local function StackSize(bag, id)
    for slot = 0, GetBagSize(bag) - 1 do
        if GetItemId(bag, slot) == id then
            local _, capacity = GetSlotStackSize(bag, slot)
            if capacity and capacity > 0 then return capacity end
        end
    end
end

local function ResultStackSize(entry, backpack, bank)
    -- Only cache a measured capacity, for the lifetime of this catalogue.
    if not entry.stackSize and backpack > 0 then
        entry.stackSize = StackSize(BAG_BACKPACK, entry.id)
    end
    if not entry.stackSize and bank > 0 then
        entry.stackSize = StackSize(BAG_BANK, entry.id) or StackSize(BAG_SUBSCRIBER_BANK, entry.id)
    end
    return entry.stackSize or catalogue.defaultStackSize
end

function catalogue.WritAmounts(entry, remaining)
    local backpack, bank = GetItemLinkStacks(entry.link)
    local yield = GetRecipeResultQuantity(entry.list, entry.index, 1)
    if yield <= 0 then return end
    local function batch(crafts)
        return { count = crafts, items = crafts * yield }
    end
    -- A writ must make enough. A top-up must fit the entire yield.
    local capacity = ResultStackSize(entry, backpack, bank)
    -- Bank slots can supply the stack limit, but each character keeps its own stack.
    local room = math.max(0, capacity - backpack)
    return {
        owned = backpack, remaining = remaining, capacity = capacity,
        writ = batch(math.ceil(remaining / yield)),
        topUp = batch(math.floor(room / yield)),
    }
end

-- Keep the full review even when a shortage prevents submitting it.
-- An ingredient shared by both recipes should only appear once.
function catalogue.AddIngredients(plan, materials, entry, count)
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
            plan.short = true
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
    plan.questId, plan.questIndex = writ.id, writ.index
    plan.daily = not writ.master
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
                catalogue.AddIngredients(plan, materials, entry, batch.count)
                if entry.maximum < batch.count and not plan.problem then
                    plan.problem = entry.problem ~= "" and entry.problem or "Cannot make enough " .. entry.name .. "."
                end
                local job = { entry = entry, count = batch.count, items = batch.items,
                    before = amounts.owned, remaining = amounts.remaining }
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
    if filter.mode == "Daily writs" or filter.mode == "Master writs" then
        return entry.amounts ~= nil
    else
        if (filter.kind ~= "All" and filter.kind ~= entry.kind)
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
