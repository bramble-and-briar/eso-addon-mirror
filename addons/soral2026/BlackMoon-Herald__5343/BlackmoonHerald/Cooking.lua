-- Blackmoon Herald. Copyright 2026 Soral. All rights reserved. Free for personal use, see LICENSE.txt.
-- The cooking station: food and drinks by what they do, with what your ingredients allow. Fish and
-- furniture stay with the game's window, one click away.
local HUD = BlackmoonHerald
local Craft = HUD.Craft
local FOOD, DRINK, FAVOURITES, UNKNOWN, FISH, FURNITURE = 1, 2, 3, 4, 5, 6

local S = { key = "cooking", scene = "provisioner", name = "cooking", title = "Cooking", craft = CRAFTING_TYPE_PROVISIONING,
    about = "Food and drinks by what they do, with what your ingredients allow.",
    taken = "Waits: CraftStore replaces this station. Switch off its cooking window, or CraftStore, to see ours.",
    hint = "Click a dish to see what it takes.",
    choices = { "Food", "Drinks", "Favorites", "Not learned yet", "Fillet fish", "Furnishings" },
    game = { [FISH] = PROVISIONER_SPECIAL_INGREDIENT_TYPE_FILLET, [FURNITURE] = PROVISIONER_SPECIAL_INGREDIENT_TYPE_FURNISHING } }
Craft.Station(S)
local state = S.state
local recipes, wanted = {}, {}
local texts = {} -- what a dish does, by item, as the game writes it only on asking

function S.Taken()
    local other = CraftStoreFixedAndImprovedLongClassName
    if not other then return false end
    local options = other.Account and other.Account.options
    return not options or options.usecook ~= false
end
function S.Game() return PROVISIONER end
function S.Keys() return PROVISIONER.mainKeybindStripDescriptor end
function S.GoTo(what) if what then ZO_MenuBar_SelectDescriptor(PROVISIONER.tabs, what) end end

local function Learn(r)
    local text = texts[r.id]
    if not text then
        local link = r.Link()
        local has, _, about = GetItemLinkOnUseAbilityInfo(link)
        text = { icon = GetItemLinkIcon(link), about = has and Craft.Plain(about) or "", level = GetItemLinkRequiredLevel(link), champion = GetItemLinkRequiredChampionPoints(link) }
        texts[r.id] = text
    end
    return text
end

-- What stands in the way of a dish, or nil.
local function Lacks(r)
    if not r.known then return "Recipe not learned" end
    for i = 1, GetNumRecipeTradeskillRequirements(r.list, r.index) do
        local craft, level = GetRecipeTradeskillRequirement(r.list, r.index, i)
        if GetNonCombatBonus(GetNonCombatBonusLevelTypeForTradeskillType(craft)) < level then return "Needs Recipe Improvement " .. level end
    end
    if r.rarity > 0 and GetNonCombatBonus(NON_COMBAT_BONUS_PROVISIONING_RARITY_LEVEL) < r.rarity then return "Needs Recipe Quality " .. r.rarity end
end

function S.Read()
    recipes, wanted = {}, {}
    for _, n in ipairs(HUD.WritNeeds()) do
        if n.craft == CRAFTING_TYPE_PROVISIONING and n.list then wanted[n.list .. " " .. n.recipe] = n.count end
    end
    for list = 1, GetNumRecipeLists() do
        local listName, count = GetRecipeListInfo(list)
        for index = 1, count do
            local known, name, parts, _, rarity, kind, station, id = GetRecipeInfo(list, index)
            if station == CRAFTING_TYPE_PROVISIONING and (kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_SPICES or kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING) and id and id ~= 0 then
                local r = { key = id, list = list, index = index, known = known, parts = parts, rarity = rarity, id = id, listName = Craft.Clean(listName), drink = kind == PROVISIONER_SPECIAL_INGREDIENT_TYPE_FLAVORING, fav = "food:" .. id }
                r.Link = function()
                    local link = known and GetRecipeResultItemLink(list, index, LINK_STYLE_DEFAULT) or ""
                    return link ~= "" and link or string.format("|H0:item:%d:1:1:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", id)
                end
                r.name = Craft.Clean(name and name ~= "" and name or GetItemLinkName(r.Link()))
                recipes[#recipes + 1] = r
            end
        end
    end
end

function S.Options(choice)
    if choice == FAVOURITES then return {} end
    return { {
        name = "Kind",
        text = function() return state.kind or "All kinds" end,
        values = function()
            local list, seen = { { key = "", name = "All kinds" } }, {}
            for _, r in ipairs(recipes) do
                if (choice == UNKNOWN and not r.known or r.known and choice ~= UNKNOWN and r.drink == (choice == DRINK)) then
                    if not seen[r.listName] then
                        seen[r.listName] = { key = r.listName, name = r.listName, value = r.listName, many = 0 }
                        list[#list + 1] = seen[r.listName]
                    end
                    seen[r.listName].many = seen[r.listName].many + 1
                    seen[r.listName].right = seen[r.listName].many .. (choice == UNKNOWN and " to learn" or " known")
                end
            end
            return list
        end,
        get = function() return state.kind end,
        set = function(value) state.kind = value end } }
end

function S.List(choice)
    local items = {}
    local there = state.kind == nil or choice == FAVOURITES -- a kind of food is no kind of drink
    if not there then
        for _, r in ipairs(recipes) do there = there or r.listName == state.kind and (choice == UNKNOWN and not r.known or r.known and choice ~= UNKNOWN and r.drink == (choice == DRINK)) end
        if not there then state.kind = nil end
    end
    for _, r in ipairs(recipes) do
        local mine
        if choice == FAVOURITES then mine = HUD.sv.craftFavourites[r.fav] elseif choice == UNKNOWN then mine = not r.known else mine = r.known and r.drink == (choice == DRINK) end
        if mine and (choice == FAVOURITES or not state.kind or r.listName == state.kind) then
            local text = Learn(r)
            if S.Matches(r.name, text.about) then
                r.icon = text.icon
                r.about = text.about ~= "" and text.about or r.listName
                r.lacks = Lacks(r)
                r.most, r.why = 0, nil
                if r.known and not r.lacks then r.most, r.why = GetMaxIterationsPossibleForRecipe(r.list, r.index) end
                r.grey = r.most < 1
                r.right = r.most > 0 and r.most .. " possible" or r.known and "Not possible" or "Not learned"
                r.writ = wanted[r.list .. " " .. r.index]
                r.below = r.writ and "Your writ wants " .. r.writ or r.known and (r.lacks or r.most < 1 and "Ingredients missing") or Craft.Level(text.level, text.champion)
                r.belowColour = r.writ and Craft.GOLD or nil
                r.first = r.writ and zo_ceil(r.writ / zo_max(GetRecipeResultQuantity(r.list, r.index, 1) or 1, 1)) or 1
                r.sort = (r.writ and 0 or r.most > 0 and 10000 or r.lacks and 30000 or 20000) - zo_min((text.level or 0) + (text.champion or 0), 9999)
                items[#items + 1] = r
            end
        end
    end
    table.sort(items, function(a, b)
        if a.sort ~= b.sort then return a.sort < b.sort end
        return a.name < b.name
    end)
    return items
end

function S.Empty(choice)
    return choice == FAVOURITES and "No favorites yet. Click the star behind a dish to keep it here." or choice == UNKNOWN and "You have learned every recipe." or "No recipes yet. Read a recipe in your bag to learn it."
end

function S.Plan(r)
    local uses = {}
    for i = 1, r.parts or 0 do
        local name = GetRecipeIngredientItemInfo(r.list, r.index, i)
        if name and name ~= "" then uses[#uses + 1] = { Craft.Clean(name), GetRecipeIngredientRequiredQuantity(r.list, r.index, i), GetCurrentRecipeIngredientCount(r.list, r.index, i) } end
    end
    local each = zo_max(GetRecipeResultQuantity(r.list, r.index, 1) or 1, 1)
    return { title = r.name .. (each > 1 and string.format(", %d each time", each) or ""), name = r.name, each = each, uses = uses, most = r.most,
        why = r.lacks or r.most < 1 and Craft.Reason(r.why) or nil,
        verb = "Cook %d",
        cost = function(n) return GetCostToCraftProvisionerItem(r.list, r.index, n) end,
        run = function(n) CraftProvisionerItem(r.list, r.index, n) end }
end

function S.Start()
    S.Read()
    for _, r in ipairs(recipes) do
        if wanted[r.list .. " " .. r.index] and r.known then
            state.kind = nil
            return r.drink and DRINK or FOOD, true
        end
    end
end
