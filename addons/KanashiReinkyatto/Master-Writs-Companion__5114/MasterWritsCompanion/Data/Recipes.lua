local MasterWritsCompanion = MasterWritsCompanion
MasterWritsCompanion.Recipes = {}

-- Result item id -> recipe, from the game API. Cached until a recipe is learned or skill points change.
local cache
local unlearned = {} -- result item id -> recipe read from its scroll, false when there is none

local function Invalidate()
  cache, unlearned = nil, {}
end

function MasterWritsCompanion.Recipes.Init()
  for _, event in ipairs({ EVENT_RECIPE_LEARNED, EVENT_MULTIPLE_RECIPES_LEARNED, EVENT_SKILL_POINTS_CHANGED }) do
    EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "Recipes", event, Invalidate)
  end
end

function MasterWritsCompanion.Recipes.Build()
  if cache then return cache end
  local byItemId = {}
  for listIndex = 1, GetNumRecipeLists() do
    local _, numRecipes = GetRecipeListInfo(listIndex)
    for recipeIndex = 1, numRecipes do
      local known, _, numIngredients = GetRecipeInfo(listIndex, recipeIndex)
      local resultLink = GetRecipeResultItemLink(listIndex, recipeIndex, LINK_STYLE_DEFAULT)
      local itemId = resultLink ~= "" and GetItemLinkItemId(resultLink) or 0
      if itemId ~= 0 then
        local _, _, yield = GetRecipeResultItemInfo(listIndex, recipeIndex)
        local ingredients = {}
        for i = 1, numIngredients do
          local _, _, quantity = GetRecipeIngredientItemInfo(listIndex, recipeIndex, i)
          table.insert(ingredients, {
            link = GetRecipeIngredientItemLink(listIndex, recipeIndex, i, LINK_STYLE_DEFAULT),
            quantity = quantity,
          })
        end
        byItemId[itemId] = {
          listIndex = listIndex,
          recipeIndex = recipeIndex,
          known = known,
          resultItemId = itemId,
          resultLink = resultLink,
          yield = yield,
          ingredients = ingredients,
        }
      end
    end
  end
  cache = byItemId
  return byItemId
end

-- The game lists a recipe's ingredients only once it is learned, but its scroll tells them to anyone. These are the
-- item ids of all scrolls, as first and last of each run without a gap (API 101052; the ids are from
-- LibCharacterKnowledge by @code65536). Scrolls added later are simply not found: the writ then says only that
-- its recipe isn't known.
local SCROLLS = {
  food = {
    45535, 45535, 45539, 45549, 45551, 45557, 45559, 45565, 45567, 45577, 45579, 45584, 45587, 45592, 45594,
    45604, 45607, 45612, 45614, 45634, 45636, 45668, 45670, 45719, 45791, 45791, 45887, 46056, 46079, 46079,
    46081, 46082, 54241, 54243, 54369, 54371, 55462, 55462, 56943, 56959, 56961, 57079, 64223, 64223, 68189,
    68232, 71060, 71063, 87682, 87684, 87688, 87689, 87692, 87694, 87698, 87698, 96960, 96968, 115029, 115029,
    120077, 120077, 120767, 120770, 133551, 133553, 139012, 139012, 139017, 139017, 153624, 153624, 153626,
    153626, 153628, 153628, 171324, 171324, 171331, 171331, 171435, 171435, 224835, 224835, 225208, 225209,
    226963, 226964,
  },
  furnishing = {
    115721, 115785, 115787, 115796, 115799, 115904, 115906, 115957, 115959, 115959, 115961, 116075, 116077,
    116213, 116216, 116216, 118916, 119226, 119228, 119236, 119238, 119288, 119290, 119293, 119295, 119312,
    119314, 119314, 119317, 119317, 119325, 119325, 119328, 119328, 119330, 119331, 119338, 119338, 119342,
    119342, 119344, 119344, 119348, 119348, 119350, 119354, 119356, 119397, 119399, 119408, 119413, 119413,
    119416, 119416, 119418, 119418, 119420, 119425, 119427, 119427, 119429, 119429, 119432, 119432, 119438,
    119440, 119443, 119446, 119451, 119451, 119462, 119465, 119467, 119472, 119476, 119491, 119518, 119518,
    119520, 119520, 119524, 119527, 119529, 119529, 119532, 119533, 119539, 119543, 119592, 119592, 121059,
    121059, 121091, 121091, 121098, 121098, 121104, 121104, 121120, 121120, 121163, 121166, 121168, 121168,
    121197, 121197, 121199, 121200, 121203, 121203, 121207, 121207, 121209, 121209, 121214, 121214, 121304,
    121311, 121313, 121313, 121315, 121315, 121365, 121366, 121369, 121369, 121371, 121374, 121545, 121546,
    126582, 126583, 126834, 126842, 126844, 127104, 132167, 132167, 132173, 132173, 132179, 132179, 132183,
    132196, 132342, 132344, 134476, 134494, 134496, 134498, 134500, 134540, 134543, 134546, 134582, 134582,
    134982, 134987, 134998, 134999, 139484, 139559, 139563, 139649, 141896, 141907, 145915, 145915, 145944,
    146017, 147651, 147657, 151972, 152120, 152237, 152238, 153723, 153735, 159498, 159504, 166727, 166959,
    167354, 167384, 171481, 171529, 171781, 171807, 175915, 176036, 181549, 181562, 181565, 181585, 182937,
    183004, 183203, 183203, 183853, 183853, 184129, 184154, 184156, 184156, 188145, 188190, 188192, 188192,
    190074, 190101, 192514, 192563, 194365, 194398, 197549, 197616, 197629, 197631, 197693, 197693, 197714,
    197714, 197756, 197775, 197784, 197788, 197849, 197851, 198059, 198094, 198479, 198549, 203319, 203353,
    207820, 207927, 211005, 211039, 211404, 211459, 212206, 212210, 212379, 212379, 212561, 212567, 212589,
    212612, 212617, 212617, 217504, 217571, 217573, 217581, 219660, 219700, 219766, 219777, 223566, 223645,
    223872, 223874, 223895, 223940, 224277, 224281, 225089, 225134, 225136, 225171, 225189, 225192, 225198,
    225199, 226777, 226783, 226897, 226907, 227313, 227313, 227428, 227473, 227476, 227478, 227513, 227519,
    227609, 227611,
  },
}

-- Result item id -> scroll link, read when the first unknown recipe of that kind is wanted.
local scrollOf = {}

local function ScrollLink(kind, itemId)
  if not scrollOf[kind] then
    local links, runs = {}, SCROLLS[kind]
    for i = 1, #runs, 2 do
      for id = runs[i], runs[i + 1] do
        local link = MasterWritsCompanion.LinkFromItemId(id)
        local result = GetItemLinkItemId(GetItemLinkRecipeResultItemLink(link, LINK_STYLE_DEFAULT))
        if result ~= 0 then links[result] = links[result] or link end
      end
    end
    scrollOf[kind] = links
  end
  return scrollOf[kind][itemId]
end

-- A recipe not learned, from its scroll. The yield (passives included) is that of the learned recipes of its kind:
-- the scroll doesn't tell it.
local function FromScroll(itemId, recipes)
  local resultLink = MasterWritsCompanion.LinkFromItemId(itemId)
  local itemType = GetItemLinkItemType(resultLink)
  local isFood = itemType == ITEMTYPE_FOOD or itemType == ITEMTYPE_DRINK
  local scroll = ScrollLink(isFood and "food" or "furnishing", itemId)
  if not scroll then return nil end
  local yield, ingredients = 1, {}
  for _, recipe in pairs(isFood and recipes or {}) do
    if recipe.known and GetItemLinkItemType(recipe.resultLink) == itemType then yield = math.max(yield, recipe.yield) end
  end
  for i = 1, GetItemLinkRecipeNumIngredients(scroll) do
    local _, _, quantity = GetItemLinkRecipeIngredientInfo(scroll, i)
    table.insert(ingredients, { link = GetItemLinkRecipeIngredientItemLink(scroll, i, LINK_STYLE_DEFAULT), quantity = quantity })
  end
  if #ingredients == 0 then return nil end
  return { known = false, resultItemId = itemId, resultLink = resultLink, yield = yield, ingredients = ingredients }
end

-- The recipe of an item, learned (known) or not; nil when nothing is known about it.
function MasterWritsCompanion.Recipes.Of(itemId)
  local recipes = MasterWritsCompanion.Recipes.Build()
  local recipe = recipes[itemId]
  if recipe and (recipe.known or #recipe.ingredients > 0) then return recipe end
  if unlearned[itemId] == nil then unlearned[itemId] = FromScroll(itemId, recipes) or false end
  return unlearned[itemId] or nil
end
