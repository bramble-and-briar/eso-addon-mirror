--[[
-------------------------------------------------------------------------------
-- WritWorthy
-------------------------------------------------------------------------------
-- Original author: ziggr (project started 2017-02-12)
--
-- Current maintainer: Sharlikran (contributions since 2022-11-12)
-- Contributor: jogietze (formerly otac0n) — GitHub PR contributions
--
-- ----------------------------------------------------------------------------
-- Unless otherwise stated, portions of this software are © ziggr and may
-- be subject to “All Rights Reserved” status due to the absence of a public
-- open-source license declaration.
--
-- ----------------------------------------------------------------------------
-- Contributions by Sharlikran are licensed under the BSD 3-Clause License:
--
-- Redistribution and use in source and binary forms, with or without
-- modification, are permitted provided that the following conditions are met:
--
-- 1. Redistributions of source code must retain the above copyright notice,
--    this list of conditions and the following disclaimer.
--
-- 2. Redistributions in binary form must reproduce the above copyright notice,
--    this list of conditions and the following disclaimer in the documentation
--    and/or other materials provided with the distribution.
--
-- 3. Neither the name of the author "Sharlikran" nor the names of previous
--    contributors may be used to endorse or promote products derived from this
--    software without specific prior written permission.
--
-- THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
-- AND ANY EXPRESS OR IMPLIED WARRANTIES ARE DISCLAIMED. IN NO EVENT SHALL THE
-- COPYRIGHT HOLDERS OR CONTRIBUTORS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
-- LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING IN
-- ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY
-- OF SUCH DAMAGE.
--
-- Maintainer Notice:
-- Redistribution of this software outside of ESOUI.com (including Bethesda.net
-- or other platforms) is discouraged unless authorized by the current
-- maintainer. Please do not redistribute or fork without attribution,
-- permission, and license compliance.
-------------------------------------------------------------------------------
]]
-- Parse a food or dring request.

local WritWorthy = _G["WritWorthy"] -- defined in WritWorthy_Define.lua

WritWorthy.Provisioning = {
  savedVarVersion = 2
}

local Provisioning = WritWorthy.Provisioning
local Util = WritWorthy.Util
local Fail = WritWorthy.Util.Fail
local Log = WritWorthy.Log

-- Master provisioning writs ask for two crafts worth of food/drink.
Provisioning.MASTER_WRIT_CRAFT_COUNT = 2

-- Recipe item link ----------------------------------------------------------

-- Everything below reads the recipe or furnishing plan item, not the
-- character's recipe book, so it also works when this character does not
-- know the recipe.

-- Recipe or furnishing plan item for a food, drink, or furnishing item id.
-- Returns recipe_link, recipe_item_id, or nil before LibCharacterKnowledge
-- has initialized or when no recipe makes this item.
function Provisioning.GetRecipeLinkFromResultItemId(result_item_id)
  local recipe_item_id = LibCharacterKnowledge.GetSourceItemIdFromResultItem(result_item_id or 0)
  if recipe_item_id == 0 then
    return nil
  end
  local recipe_link = string.format("|H1:item:%d:1:36:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h", recipe_item_id)
  return recipe_link, recipe_item_id
end

-- How many result items one craft makes, or nil if the recipe indices or
-- quantity cannot be read.
function Provisioning.GetRecipeResultPerCraft(recipe_link)
  local recipe_list_index, recipe_index = GetItemLinkGrantedRecipeIndices(recipe_link)
  if not (recipe_list_index and recipe_index) then
    return nil
  end
  local result_per_craft = GetRecipeResultQuantity(recipe_list_index, recipe_index, 1)
  if not result_per_craft or result_per_craft < 1 then
    return nil
  end
  return result_per_craft
end

-- Ingredients for craft_count crafts of this recipe.
function Provisioning.CreateRecipeMatList(recipe_link, craft_count)
  local MatRow = WritWorthy.MatRow
  local mat_list = {}
  if craft_count < 1 then
    return mat_list
  end
  for ingredient_index = 1, GetItemLinkRecipeNumIngredients(recipe_link) do
    local _, _, required_count = GetItemLinkRecipeIngredientInfo(recipe_link, ingredient_index)
    local ingredient_link = GetItemLinkRecipeIngredientItemLink(recipe_link, ingredient_index, LINK_STYLE_DEFAULT)
    if 0 < required_count and ingredient_link and ingredient_link ~= "" then
      table.insert(mat_list, MatRow:FromLink(ingredient_link, required_count * craft_count))
    end
  end
  return mat_list
end

-- "Recipe not known", or with the recipe-item setting on, a precolored line:
-- red "Recipe not known: " plus the recipe item in its display quality color.
-- Second return is true when the line already contains color tags.
function Provisioning.GetRecipeLackMessage(recipe_link)
  if not (recipe_link and WritWorthy.IsTooltipRecipeItemEnabled()) then
    return WritWorthy.Str("know_err_recipe")
  end
  local recipe_name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(recipe_link))
  local recipe_item_text = "[" .. recipe_name .. "]"
  local display_quality = GetItemLinkDisplayQuality(recipe_link)
  local colored_recipe_item = GetItemQualityColor(display_quality):Colorize(recipe_item_text)
  local lack_prefix = string.format(WritWorthy.Str("know_err_recipe_item"), "")
  local colored_lack_prefix = WritWorthy.Util.color(WritWorthy.Util.COLOR_RED, lack_prefix)
  return colored_lack_prefix .. colored_recipe_item, true
end

-- Recipe --------------------------------------------------------------------

Provisioning.Recipe = {}
local Recipe = Provisioning.Recipe
function Recipe:New(args)
  local o = {
    class = "provisioning",
    fooddrink_item_id = args.fooddrink_item_id, -- int(33526)
    recipe_item_id = args.recipe_item_id, -- int(45888)
    recipe_link = args.recipe_link, -- "|H1:item:45888:1:36:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0:0|h|h"
    is_known = args.is_known, -- true
    mat_list = {}, -- list of MatRow ingredients
    fooddrink_link = nil,
    fooddrink_name = nil
  }

  setmetatable(o, self)
  self.__index = self
  return o
end

function Recipe:FromFoodDrinkItemID(fooddrink_item_id)
  local o = Recipe:New({ fooddrink_item_id = fooddrink_item_id })
  local recipe_link, recipe_item_id = Provisioning.GetRecipeLinkFromResultItemId(fooddrink_item_id)
  if not recipe_link then
    return nil
  end
  o.recipe_item_id = recipe_item_id
  o.recipe_link = recipe_link
  o.fooddrink_link = GetItemLinkRecipeResultItemLink(o.recipe_link, LINK_STYLE_DEFAULT)
  o.fooddrink_name = WritWorthy.FoodDrink(GetItemLinkItemId(o.fooddrink_link))
  o.is_known = IsItemLinkRecipeKnown(o.recipe_link)

  local r = { GetItemLinkItemType(o.fooddrink_link) }
  o.fooddrink_item_type = r[1]
  o.fooddrink_specialized_item_type = r[2]

  local log_t = {}
  log_t.fooddrink_item_id = fooddrink_item_id
  log_t.recipe_item_id = o.recipe_item_id
  log_t.recipe_link = o.recipe_link
  log_t.fooddrink_link = o.fooddrink_link
  log_t.fooddrink_name = o.fooddrink_name
  log_t.is_known = o.is_known
  log_t.fooddrink_item_type = o.fooddrink_item_type
  log_t.fooddrink_specialized_item_type = o.fooddrink_specialized_item_type
  Log:Add(log_t)

  o.mat_list = Provisioning.CreateRecipeMatList(o.recipe_link, Provisioning.MASTER_WRIT_CRAFT_COUNT)
  return o
end

-- Provisioning --------------------------------------------------------------

-- Find a recipe by fooddrink_item_id
--
-- First time this runs, we decompress a list of all 554 recipe names.
-- Takes 1+ second!
--
-- Second-and-later times this runs, it's O(1) instantaneous.
--
-- returns a Recipe{} instance.
--
function Provisioning.FindRecipe(fooddrink_item_id)
  local recipe = Recipe:FromFoodDrinkItemID(fooddrink_item_id)
  if not recipe then
    return Fail("WritWorthy: recipe not found:" .. tostring(fooddrink_item_id))
  end
  return recipe
end

Provisioning.Parser = {
  class = "provisioning"
}
local Parser = Provisioning.Parser

function Parser:New()
  local o = {
    recipe = nil, -- Recipe{}
    crafting_type = CRAFTING_TYPE_PROVISIONING
  }
  setmetatable(o, self)
  self.__index = self
  return o
end

function Parser:ParseItemLink(item_link)
  Log:StartNewEvent("ParseItemLink: %s %s", self.class, item_link)
  local fields = Util.ToWritFields(item_link)
  self.recipe = Provisioning.FindRecipe(fields.writ1)
  if not self.recipe then
    return nil
  end
  self.requested_item_id = fields.writ1
  -- Without a per-craft yield, needed_count stays nil: the Ct column is blank
  -- and backpack items are not counted, but materials and knowledge still show.
  self.result_per_craft = Provisioning.GetRecipeResultPerCraft(self.recipe.recipe_link)
  if self.result_per_craft then
    self.needed_count = self.result_per_craft * Provisioning.MASTER_WRIT_CRAFT_COUNT
  end
  -- Food and drink: only counted from the backpack when the user opts in.
  self.result_is_consumable = true
  self:SetOwnedCount(0)
  return self
end

function Parser:DoesResultItemMatch(item_link)
  return GetItemLinkItemId(item_link) == self.requested_item_id
end

function Parser:SetOwnedCount(owned_count)
  self.owned_count = owned_count
  self.craft_mat_list = nil
  if not self.needed_count then
    self.still_needed_count = nil
    self.times_to_craft = Provisioning.MASTER_WRIT_CRAFT_COUNT
    return
  end
  self.still_needed_count = zo_max(self.needed_count - owned_count, 0)
  self.times_to_craft = zo_ceil(self.still_needed_count / self.result_per_craft)
end

function Parser:ToMatList()
  return self.recipe.mat_list
end

function Parser:ToCraftMatList()
  if self.times_to_craft < 1 then
    return {}
  end
  -- recipe.mat_list is built for 2 crafts; scale to remaining crafts.
  if self.times_to_craft == 2 then
    return self.recipe.mat_list
  end
  if not self.craft_mat_list then
    local MatRow = WritWorthy.MatRow
    self.craft_mat_list = {}
    for _, mat_row in ipairs(self.recipe.mat_list) do
      local craft_ct = (mat_row.ct / 2) * self.times_to_craft
      table.insert(self.craft_mat_list, MatRow:FromLink(mat_row.link, craft_ct))
    end
  end
  return self.craft_mat_list
end

function Parser:ToKnowList()
  Log:StartNewEvent("ToKnowList: %s", self.class)
  local Know = WritWorthy.Know
  local lack_msg, lack_msg_colored = Provisioning.GetRecipeLackMessage(self.recipe.recipe_link)
  local k = Know:New(
    {
      name = "recipe",
      is_known = self.recipe.is_known,
      lack_msg = lack_msg,
      lack_msg_colored = lack_msg_colored,
      how = WritWorthy.Know.KNOW.RECIPE
    }
  )
  local r = { k }
  if self.recipe.fooddrink_item_type == ITEMTYPE_FOOD then
    local chef = WritWorthy.RequiredSkill.PR_FOOD_4X:ToKnow()
    chef.is_warn = true
    table.insert(r, chef)
  elseif self.recipe.fooddrink_item_type == ITEMTYPE_DRINK then
    local brewer = WritWorthy.RequiredSkill.PR_DRINK_4X:ToKnow()
    brewer.is_warn = true
    table.insert(r, brewer)
  end
  return r
end

function Parser:ToDolRequest(unique_id)
  if self.times_to_craft < 1 then
    return nil
  end
  local o = {}
  o[1] = self.recipe.recipe_item_id -- recipeId
  o[2] = self.times_to_craft -- timesToMake
  o[3] = true -- autocraft
  o[4] = unique_id -- reference
  return {
    ["function"] = "CraftProvisioningItemByRecipeId",
    ["args"] = o
  }
end
