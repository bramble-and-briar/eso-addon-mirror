local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Plan = {
  FOOD_STACK_SIZE = 100,
  MAX_YIELD = 4,
  ITEMS_PER_PROVISIONING_WRIT = 8,
}

local TYPE_ORDER = {
  blacksmithing = 1, clothier = 2, woodworking = 3, jewelry = 4, alchemy = 5, enchanting = 6, provisioning = 7,
}
-- Gear writ labels and icons; gear crafting itself is in GearCraft.lua.
local GEAR_LABEL = L.CRAFT_TAB
local GEAR_ICON = {
  blacksmithing = "esoui/art/inventory/inventory_tabicon_craftbag_blacksmithing_up.dds",
  clothier = "esoui/art/inventory/inventory_tabicon_craftbag_clothing_up.dds",
  woodworking = "esoui/art/inventory/inventory_tabicon_craftbag_woodworking_up.dds",
  jewelry = "esoui/art/inventory/inventory_tabicon_craftbag_jewelrycrafting_up.dds",
}
local FOOD_ICON = "esoui/art/treeicons/provisioner_indexicon_meat_up.dds"
-- Holiday writs show their writ's own icon and kind.
local EVENT_ICON = {
  witches = "/esoui/art/icons/master_writ_witchesfestival.dds", newlife = "/esoui/art/icons/master_writ-newlife.dds",
  deepwinter = "/esoui/art/icons/master_writ-newlife.dds", imperial = "/esoui/art/icons/master_writ-newlife.dds",
}
local EVENT_LABEL = L.EVENT_LABEL
local DRINK_ICON = "esoui/art/treeicons/provisioner_indexicon_beer_up.dds"
-- Real potion and poison links (a potion's icon depends on its effects); only their icons are used.
local SAMPLE_POTION_LINK = "|H0:item:54339:308:50:0:0:0:0:0:0:0:0:0:0:0:0:36:1:0:0:0:65536|h|h"
local SAMPLE_POISON_LINK = "|H0:item:76833:30:3:0:0:0:0:0:0:0:0:0:0:0:0:36:1:0:0:0:525312|h|h"
local GLYPH_LABEL = {
  [ITEMTYPE_GLYPH_ARMOR] = L.TYPE_GLYPH_ARMOR,
  [ITEMTYPE_GLYPH_WEAPON] = L.TYPE_GLYPH_WEAPON,
  [ITEMTYPE_GLYPH_JEWELRY] = L.TYPE_GLYPH_JEWELRY,
}

local INGREDIENT_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }
-- Problems nothing but learning can fix: such writs start skipped (once per session).
local AUTO_SKIP_PROBLEMS = {
  [L.PROBLEM_STYLE_UNKNOWN] = true, [L.PROBLEM_RECIPE_UNKNOWN] = true, [L.PROBLEM_TRAIT_UNKNOWN] = true,
  [L.PROBLEM_GOLD_GLYPH] = true, [L.PROBLEM_THREE_REAGENTS] = true,
}

-- Prices are cached for the session by MasterWritsCompanion.Price.
local function PriceOf(link)
  return MasterWritsCompanion.Price.Of(link)
end

local function Owned(link)
  local backpack, bank, craftBag = GetItemLinkStacks(link)
  return backpack + bank + craftBag
end

-- Crafted items may differ in non-id fields: count by item id, own items only (MasterWritsCompanion.IsMine).
local function CountInBag(bag, itemId)
  local count = 0
  for slot = 0, GetBagSize(bag) - 1 do
    if GetItemId(bag, slot) == itemId and MasterWritsCompanion.IsMine(bag, slot) then
      count = count + GetSlotStackSize(bag, slot)
    end
  end
  return count
end

-- Returns total, backpack, bank.
function MasterWritsCompanion.Plan.CountItem(itemId)
  local backpack = CountInBag(BAG_BACKPACK, itemId)
  local bank = CountInBag(BAG_BANK, itemId) + CountInBag(BAG_SUBSCRIBER_BANK, itemId)
  return backpack + bank, backpack, bank
end

-- Free room in stacks of this item already in the backpack; new items fill these first.
function MasterWritsCompanion.Plan.PartialStackRoom(itemId)
  local room = 0
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    -- A new craft stacks only onto this character's own stacks.
    if GetItemId(BAG_BACKPACK, slot) == itemId and MasterWritsCompanion.IsMine(BAG_BACKPACK, slot) then
      local stack, maxStack = GetSlotStackSize(BAG_BACKPACK, slot)
      room = room + (maxStack - stack)
    end
  end
  return room
end

-- Without an item id (potions differ by effects, not id) no partial stacks are assumed.
function MasterWritsCompanion.Plan.SlotsFor(itemId, count, stackSize)
  local room = itemId and MasterWritsCompanion.Plan.PartialStackRoom(itemId) or 0
  return math.ceil(math.max(0, count - room) / (stackSize or MasterWritsCompanion.Plan.FOOD_STACK_SIZE))
end

-- Real links of owned materials by item id, read once; refreshed after the addon's crafting or banking
-- (MasterWritsCompanion.Plan.ForgetLinks) or a reload. Falls back to a constructed link.
local ownedLinks

function MasterWritsCompanion.Plan.ForgetLinks()
  ownedLinks = nil
end

local function OwnedLinks()
  if ownedLinks then return ownedLinks end
  local links = {}
  local function Add(bag, slot)
    local id = GetItemId(bag, slot)
    if id ~= 0 and not links[id] then
      links[id] = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
    end
  end
  for _, bag in ipairs(INGREDIENT_BAGS) do
    for slot = 0, GetBagSize(bag) - 1 do
      Add(bag, slot)
    end
  end
  for _, data in pairs(SHARED_INVENTORY:GenerateFullSlotData(nil, BAG_VIRTUAL)) do
    Add(data.bagId, data.slotIndex)
  end
  ownedLinks = links
  return links
end

-- Material kind for the Materials Used tabs; gear writs set their own (Base, Upgrade, Trait, Style).
local INGREDIENT_KIND = { provisioning = "Ingredient", alchemy = "Reagent", enchanting = "Rune" }

local function FillCrafting(group, recipe)
  group.crafts = math.ceil(math.max(0, group.required - group.have) / recipe.yield)
  group.produce = group.crafts * recipe.yield
  group.slots = MasterWritsCompanion.Plan.SlotsFor(recipe.resultItemId, group.produce, recipe.stackSize)
  -- For the session totals: everything the queued writs take, and the part already in crafted items.
  local totalCrafts = math.ceil(group.selectedCount * group.perWrit / recipe.yield)
  local usedCrafts = math.min(totalCrafts, math.ceil((group.ready or 0) * group.perWrit / recipe.yield))
  for _, ingredient in ipairs(recipe.ingredients) do
    local entry = {
      link = ingredient.link,
      kind = INGREDIENT_KIND[group.type],
      need = ingredient.quantity * group.crafts,
      have = Owned(ingredient.link),
      total = ingredient.quantity * totalCrafts,
      -- What one writ takes (a share of a craft): for gold per voucher, queued or not.
      perWrit = ingredient.quantity * group.perWrit / recipe.yield,
      used = ingredient.quantity * usedCrafts,
    }
    table.insert(group.ingredients, entry)
    if entry.have < entry.need then
      table.insert(group.shortIngredients, entry)
    end
  end
end

-- taken: item id -> { bag, bank } other writs of the same food (a master and a holiday one) already count.
local function FillProvisioning(group, taken)
  local foodItemId = group.writs[1].foodItemId
  local recipe = foodItemId and MasterWritsCompanion.Recipes.Of(foodItemId)
  local foodLink = recipe and recipe.resultLink or MasterWritsCompanion.LinkFromItemId(foodItemId)
  -- Holiday writs (food or furnishings, made the same way from a recipe) want their own count.
  local perWrit = group.writs[1].eventCount or MasterWritsCompanion.Plan.ITEMS_PER_PROVISIONING_WRIT

  group.perWrit = perWrit
  group.name = MasterWritsCompanion.ItemName(foodLink)
  group.quality = GetItemLinkFunctionalQuality(foodLink)
  local isDrink = GetItemLinkItemType(foodLink) == ITEMTYPE_DRINK
  group.typeLabel = isDrink and L.TYPE_DRINK or L.TYPE_FOOD
  group.typeIcon = isDrink and DRINK_ICON or FOOD_ICON
  group.required = group.selectedCount * perWrit

  local have, haveBag, haveBank, _ = 0, 0, 0
  if foodItemId then
    _, haveBag, haveBank = MasterWritsCompanion.Plan.CountItem(foodItemId)
    local used = taken[foodItemId] or { bag = 0, bank = 0 }
    taken[foodItemId] = used
    haveBag, haveBank = haveBag - used.bag, haveBank - used.bank
    have = haveBag + haveBank
    local fromBag = math.min(haveBag, group.required)
    used.bag, used.bank = used.bag + fromBag, used.bank + math.min(haveBank, group.required - fromBag)
  end
  group.have = have
  group.readyBag = math.floor(haveBag / perWrit)
  group.readyBank = math.floor(haveBank / perWrit)
  group.ready = math.min(group.selectedCount, math.floor(have / perWrit))

  group.crafts, group.produce, group.slots = 0, 0, 0
  if not recipe or not recipe.known then
    group.problem = L.PROBLEM_RECIPE_UNKNOWN
  end
  if recipe then
    group.recipe = recipe
    FillCrafting(group, recipe)
  end
end

-- The reagent combinations of a potion, cheapest first: { combo, cost (one craft, nil when a reagent has no
-- price), kept (needs a Keep materials reagent), enough (owned for that many crafts) }. Those without a full
-- price come after the priced ones, the usable ones first.
function MasterWritsCompanion.Plan.RankCombos(combos, crafts, links)
  links = links or {}
  local ranked = {}
  for _, combo in ipairs(combos) do
    local entry = { combo = combo, cost = 0, kept = false, enough = true, order = table.concat(combo, ",") }
    for _, id in ipairs(combo) do
      local link = links[id] or MasterWritsCompanion.LinkFromItemId(id)
      local price = PriceOf(link)
      entry.cost = entry.cost and price and entry.cost + price or nil
      entry.enough = entry.enough and Owned(link) >= crafts
      entry.kept = entry.kept or MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(id))
    end
    table.insert(ranked, entry)
  end
  table.sort(ranked, function(a, b)
    if a.cost ~= b.cost then
      if not (a.cost and b.cost) then return a.cost ~= nil end
      return a.cost < b.cost
    end
    if a.kept ~= b.kept then return not a.kept end
    if a.enough ~= b.enough then return a.enough end
    if #a.combo ~= #b.combo then return #a.combo < #b.combo end
    return a.order < b.order
  end)
  return ranked
end

-- Another combination may stand in for the cheapest one: the player's setting. Without a price addon nothing is
-- known to be cheapest, so whatever the player has will do.
function MasterWritsCompanion.Plan.MayReplaceReagents()
  return MasterWritsCompanion.sv.replaceReagents == true or not MasterWritsCompanion.Price.Available()
end

-- For this many crafts: the cheapest combination, and the cheapest one the player can make now without Keep
-- materials (the same one, or nil). The third result: every combination, ranked.
function MasterWritsCompanion.Plan.ReagentChoices(effectKey, crafts, links)
  local ranked = MasterWritsCompanion.Plan.RankCombos(MasterWritsCompanion.Alchemy.UsableCombos(effectKey), crafts, links)
  for _, entry in ipairs(ranked) do
    if entry.enough and not entry.kept then return ranked[1], entry, ranked end
  end
  return ranked[1], nil, ranked
end

-- What a replacement changed, for the blue mark in the list: reagents left out (and whether they are kept or
-- short), reagents used instead, and the gold it adds per writ (nil without both prices).
local function Replacement(cheapest, chosen, crafts, craftsPerWrit, links)
  local function Without(combo, other)
    local has, result = {}, {}
    for _, id in ipairs(other) do has[id] = true end
    for _, id in ipairs(combo) do
      if not has[id] then table.insert(result, id) end
    end
    return result
  end
  local result = { out = {}, used = {}, kept = {}, short = {} }
  for _, id in ipairs(Without(cheapest.combo, chosen.combo)) do table.insert(result.out, links[id] or MasterWritsCompanion.LinkFromItemId(id)) end
  for _, id in ipairs(Without(chosen.combo, cheapest.combo)) do table.insert(result.used, links[id] or MasterWritsCompanion.LinkFromItemId(id)) end
  for _, id in ipairs(cheapest.combo) do
    local link = links[id] or MasterWritsCompanion.LinkFromItemId(id)
    if MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(id)) then
      table.insert(result.kept, link)
    elseif Owned(link) < crafts then
      table.insert(result.short, link)
    end
  end
  result.extra = cheapest.cost and chosen.cost and (chosen.cost - cheapest.cost) * craftsPerWrit or nil
  return result
end

local function FillAlchemy(group, potionIndex, links)
  local writ = group.writs[1]
  local isPoison = MasterWritsCompanion.Alchemy.IsPoison(writ.fields[1])
  local perWrit = MasterWritsCompanion.Alchemy.ITEMS_PER_WRIT

  group.isPoison = isPoison
  group.effectKey = MasterWritsCompanion.Alchemy.EffectKeyOf(writ)
  group.perWrit = perWrit
  group.name = MasterWritsCompanion.Alchemy.WritPotionName(group.link)
  group.effectOrder = MasterWritsCompanion.Alchemy.EffectOrder(group.effectKey)
  group.quality = GetItemLinkFunctionalQuality(group.link)
  group.typeLabel = isPoison and L.TYPE_POISON or L.TYPE_POTION
  -- The icon of the potion the writ asks for, once one has been seen; a generic one before.
  group.typeIcon = MasterWritsCompanion.Alchemy.IconFor(isPoison, group.effectKey)
    or (GetItemLinkInfo(isPoison and SAMPLE_POISON_LINK or SAMPLE_POTION_LINK))
  group.required = group.selectedCount * perWrit
  -- Writs listing the same effects in another order share one potion pool, each taking what it needs.
  local entry = potionIndex[MasterWritsCompanion.Alchemy.IndexKey(isPoison, group.effectKey)] or { bag = 0, bank = 0 }
  local need = group.selectedCount * perWrit
  local takeBag = math.min(entry.bag - (entry.takenBag or 0), need)
  local takeBank = math.min(entry.bank - (entry.takenBank or 0), need - takeBag)
  entry.takenBag, entry.takenBank = (entry.takenBag or 0) + takeBag, (entry.takenBank or 0) + takeBank
  group.have = takeBag + takeBank
  group.readyBag = math.floor(takeBag / perWrit)
  group.readyBank = math.floor(takeBank / perWrit)
  group.ready = math.min(group.selectedCount, math.floor(group.have / perWrit))

  group.crafts, group.produce, group.slots = 0, 0, 0
  local yield = MasterWritsCompanion.Alchemy.Yield(isPoison)
  local crafts = math.ceil(math.max(0, group.required - group.have) / yield)
  local solventId = MasterWritsCompanion.Alchemy.SolventItemId(isPoison)
  local cheapest, atHand, ranked = MasterWritsCompanion.Plan.ReagentChoices(group.effectKey, crafts, links)
  if not cheapest then
    group.problem = #MasterWritsCompanion.Alchemy.Combos(group.effectKey) > 0 and L.PROBLEM_THREE_REAGENTS
      or L.PROBLEM_NO_COMBINATION
    return
  end
  local chosen = cheapest
  local crafted = MasterWritsCompanion.sv.alchemyCrafted and MasterWritsCompanion.sv.alchemyCrafted[group.key]
  if crafts == 0 then
    -- All made: the session history counts the reagents really crafted with.
    if crafted and MasterWritsCompanion.Alchemy.ResultKey(crafted) == group.effectKey then chosen = { combo = crafted } end
  elseif (cheapest.kept or not cheapest.enough) and MasterWritsCompanion.Plan.MayReplaceReagents() then
    -- Nothing at hand to replace with: the cheapest without Keep materials, to buy.
    chosen = atHand
    for _, entry in ipairs(chosen and {} or ranked) do
      if not entry.kept then
        chosen = entry
        break
      end
    end
    if not chosen then
      group.problem = L.PROBLEM_ONLY_KEPT_REAGENTS
      return
    end
    if chosen ~= cheapest and MasterWritsCompanion.Price.Available() then
      group.replaced = Replacement(cheapest, chosen, crafts, perWrit / yield, links)
    end
  end
  local combo = chosen.combo

  local ingredients = { { itemId = solventId, link = links[solventId] or MasterWritsCompanion.LinkFromItemId(solventId), quantity = 1 } }
  for _, id in ipairs(combo) do
    table.insert(ingredients, { itemId = id, link = links[id] or MasterWritsCompanion.LinkFromItemId(id), quantity = 1 })
  end
  group.recipe = { known = true, yield = yield, ingredients = ingredients }
  FillCrafting(group, group.recipe)
  -- For MarkShort: what finishes the next writ, and whether another recipe the player allows could.
  group.nextWrit = math.ceil((perWrit - group.have % perWrit) / yield)
  for _, entry in ipairs(crafts > 0 and MasterWritsCompanion.Plan.MayReplaceReagents() and ranked or {}) do
    local enough = not entry.kept
    for _, id in ipairs(entry.combo) do enough = enough and Owned(links[id] or MasterWritsCompanion.LinkFromItemId(id)) >= group.nextWrit end
    group.otherRecipe = group.otherRecipe or enough
  end
end

-- Alchemy writs short of reagents: group.short = { one = too few even for one writ } or { all = enough for one, but not
-- for every queued writ that takes them }, each a list of { link, have, need }. Nothing is shared out between the
-- writs: which of them to make is the player's choice. Writs held back for Keep materials count for nothing.
local function MarkShort(groups)
  local demand = {}
  local function Each(fn)
    for _, group in ipairs(groups) do
      if group.type == "alchemy" and (group.crafts or 0) > 0 and group.recipe and not group.kept then fn(group) end
    end
  end
  Each(function(group)
    for _, ingredient in ipairs(group.ingredients) do
      local id = GetItemLinkItemId(ingredient.link)
      demand[id] = (demand[id] or 0) + ingredient.need
    end
  end)
  Each(function(group)
    local one, all = {}, {}
    for i, ingredient in ipairs(group.ingredients) do
      local need = group.recipe.ingredients[i].quantity * group.nextWrit
      local total = demand[GetItemLinkItemId(ingredient.link)]
      if ingredient.have < need then table.insert(one, { link = ingredient.link, have = ingredient.have, need = need }) end
      if ingredient.have < total then table.insert(all, { link = ingredient.link, have = ingredient.have, need = total }) end
    end
    if #one > 0 and not group.otherRecipe then
      group.short = { one = one }
    elseif #all > 0 then
      group.short = { all = all }
    end
  end)
end

-- "Craft a Rubedite Dagger; Quality: Epic; Trait: Defending; Set: ...; Style: ..." -> item plus set, trait, style.
local function FillGear(group, gearIndex)
  local writ = group.writs[1]
  -- Names from the writ's numbers (any client language).
  local fields = writ.fields
  group.setName = MasterWritsCompanion.CapitalFirst(zo_strformat("<<1>>", GetItemSetName(fields[4])))
  group.styleName = fields[6] > 0 and zo_strformat("<<1>>", GetItemStyleName(fields[6])) or nil
  group.traitName = zo_strformat("<<1>>", GetString("SI_ITEMTRAITTYPE", fields[5]))
  local rawItem = MasterWritsCompanion.Gear.ItemName(group.link)
  group.indexKey = MasterWritsCompanion.Gear.WritKey(writ)
  -- English writ texts lowercase some words ("platinum Necklace"): see MasterWritsCompanion.GearDisplayName.
  group.name = MasterWritsCompanion.GearDisplayName(rawItem)
  local entry = gearIndex[group.indexKey] or { bag = 0, bank = 0 }
  group.readyBag, group.readyBank = entry.bag, entry.bank

  -- One item per writ: base material, improvement steps, trait stone and style material, for the writs left.
  local done = math.min(group.selectedCount, entry.bag + entry.bank)
  local remaining = group.selectedCount - done
  local perItem = {}
  for _, material in ipairs(MasterWritsCompanion.Gear.Materials(group.type, writ.fields)) do
    table.insert(perItem, { link = MasterWritsCompanion.LinkFromItemId(material.itemId), quantity = material.quantity, kind = material.kind })
  end
  local traitStone = MasterWritsCompanion.KeyItems.TraitStone(writ.fields[5])
  local styleMaterial = MasterWritsCompanion.KeyItems.StyleMaterial(writ.fields[6])
  group.styled = writ.fields[6] > 0
  group.mimic = group.styled and MasterWritsCompanion.Session.UsesMimic(group.key) or nil
  if group.mimic then
    styleMaterial = MasterWritsCompanion.LinkFromItemId(MasterWritsCompanion.Gear.MIMIC_STONE_ID)
  end
  if traitStone then
    table.insert(perItem, { link = traitStone, quantity = 1, kind = "Trait" })
  end
  if styleMaterial then
    table.insert(perItem, { link = styleMaterial, quantity = 1, kind = "Style" })
  end
  for _, material in ipairs(perItem) do
    local need = {
      link = material.link, kind = material.kind, need = remaining * material.quantity, have = Owned(material.link),
      total = group.selectedCount * material.quantity, used = done * material.quantity, perWrit = material.quantity,
    }
    table.insert(group.ingredients, need)
    if need.have < need.need then
      table.insert(group.shortIngredients, need)
    end
  end
  group.typeLabel = GEAR_LABEL[group.type]
  group.typeIcon = GEAR_ICON[group.type]
  group.quality = writ.fields[3] >= 1 and writ.fields[3] <= 5 and writ.fields[3] or GetItemLinkFunctionalQuality(group.link)
  group.perWrit = MasterWritsCompanion.Gear.ITEMS_PER_WRIT
  group.required = group.selectedCount
  group.have = entry.bag + entry.bank
  group.ready = math.min(group.selectedCount, group.have)
  group.crafts = 0
  group.produce, group.slots = remaining, remaining
  group.problem = MasterWritsCompanion.Plan.WritProblem(writ)
  group.improvementNotMaxed = group.quality == 5 and not MasterWritsCompanion.Gear.IsImprovementMaxed(group.type) or nil
end

local function FillEnchanting(group, glyphIndex, links)
  local writ = group.writs[1]
  local text = GenerateMasterWritBaseText(group.link)
  local spec, problem = MasterWritsCompanion.Enchanting.Recipe(writ)

  group.perWrit = MasterWritsCompanion.Enchanting.ITEMS_PER_WRIT
  group.name = MasterWritsCompanion.WritItemName(text, L.GEAR_NAME_PATTERN)
  local glyphLink = MasterWritsCompanion.LinkFromItemId(writ.fields[1])
  group.typeLabel = GLYPH_LABEL[GetItemLinkItemType(glyphLink)] or L.TYPE_GLYPH
  group.typeIcon = (GetItemLinkInfo(glyphLink))
  group.quality = spec and spec.quality or GetItemLinkFunctionalQuality(group.link)
  group.required = group.selectedCount * group.perWrit
  group.have = 0
  group.crafts, group.produce, group.slots = 0, 0, 0
  if not spec then
    group.problem = problem
    return
  end

  group.indexKey = spec.indexKey
  if MasterWritsCompanion.Enchanting.NeedsGoldAspect(spec.quality) and not MasterWritsCompanion.Enchanting.CanUseGoldAspect() then
    group.problem = L.PROBLEM_GOLD_GLYPH
  end
  local entry = glyphIndex[spec.indexKey] or { bag = 0, bank = 0 }
  group.have = entry.bag + entry.bank
  group.readyBag, group.readyBank = entry.bag, entry.bank
  group.ready = math.min(group.selectedCount, group.have)

  local ingredients = {}
  for _, id in ipairs(spec.runes) do
    table.insert(ingredients, { itemId = id, link = links[id] or MasterWritsCompanion.LinkFromItemId(id), quantity = 1 })
  end
  group.recipe = { known = true, yield = MasterWritsCompanion.Enchanting.YIELD, stackSize = MasterWritsCompanion.Enchanting.STACK_SIZE, ingredients = ingredients }
  FillCrafting(group, group.recipe)
end

-- Where a material stands in a writ's tooltip, told by its type: the style material or the solvent, then what the item
-- is made of, then the rest.
local MATERIAL_RANK = {
  [ITEMTYPE_STYLE_MATERIAL] = 1, [ITEMTYPE_POTION_BASE] = 1, [ITEMTYPE_POISON_BASE] = 1,
  [ITEMTYPE_BLACKSMITHING_MATERIAL] = 2, [ITEMTYPE_CLOTHIER_MATERIAL] = 2, [ITEMTYPE_WOODWORKING_MATERIAL] = 2,
  [ITEMTYPE_JEWELRYCRAFTING_MATERIAL] = 2, [ITEMTYPE_FURNISHING_MATERIAL] = 2,
}

-- One writ's recipe for its tooltip, nothing made yet: { materials = { { link, need, have, kept, quality } }, cost (nil
-- without any price), partial (some have none) }. perCraft: what one craft takes.
-- The cost is the writ's exact share, as in the G/V column.
-- byPrice: the rest goes by price alone (alchemy), else by quality first.
local function RecipeView(perCraft, perWrit, yield, byPrice)
  local view = { materials = {} }
  for order, ingredient in ipairs(perCraft) do
    local price = PriceOf(ingredient.link)
    if price then
      view.cost = (view.cost or 0) + price * ingredient.quantity * perWrit / yield
    else
      view.partial = true
    end
    table.insert(view.materials, {
      link = ingredient.link, need = ingredient.quantity * math.ceil(perWrit / yield), have = Owned(ingredient.link),
      kept = MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(GetItemLinkItemId(ingredient.link))),
      quality = GetItemLinkFunctionalQuality(ingredient.link), order = order,
      rank = MATERIAL_RANK[(GetItemLinkItemType(ingredient.link))] or 3,
      -- Without a price first: nothing says it is dear.
      price = price or 0,
    })
  end
  -- White to gold, the cheaper first; else as in the recipe.
  table.sort(view.materials, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if not byPrice and a.quality ~= b.quality then return a.quality < b.quality end
    if a.price ~= b.price then return a.price < b.price end
    return a.order < b.order
  end)
  return view
end

-- Why this character can't craft a writ (shown in the list and in the writ's tooltip), or nil. Food: see Recipes.Of.
function MasterWritsCompanion.Plan.WritProblem(writ)
  local fields = writ.fields
  if writ.foodItemId then return nil end
  if writ.type == "alchemy" then
    local key = MasterWritsCompanion.Alchemy.EffectKeyOf(writ)
    if #MasterWritsCompanion.Alchemy.UsableCombos(key) > 0 then return nil end
    return #MasterWritsCompanion.Alchemy.Combos(key) > 0 and L.PROBLEM_THREE_REAGENTS or L.PROBLEM_NO_COMBINATION
  elseif writ.type == "enchanting" then
    local spec, problem = MasterWritsCompanion.Enchanting.Recipe(writ)
    if not spec then return problem end
    if MasterWritsCompanion.Enchanting.NeedsGoldAspect(spec.quality) and not MasterWritsCompanion.Enchanting.CanUseGoldAspect() then
      return L.PROBLEM_GOLD_GLYPH
    end
    return nil
  end
  if MasterWritsCompanion.Gear.IsStyleKnown(fields[6], fields[1]) == false then return L.PROBLEM_STYLE_UNKNOWN end
  local traitKnown, traitCount = MasterWritsCompanion.Gear.TraitResearch(fields)
  local setNeeds = MasterWritsCompanion.Gear.SetTraitsRequired(fields[4])
  if traitKnown == false then return L.PROBLEM_TRAIT_UNKNOWN end
  if traitCount and setNeeds and traitCount < setNeeds then return string.format(L.PROBLEM_SET_TRAITS, setNeeds, traitCount) end
  return nil
end

-- What a writ takes (RecipeView), nil when unknown. For alchemy the cheapest reagents, and a second recipe when
-- those are missing or kept: the cheapest the player can make now.
function MasterWritsCompanion.Plan.WritRecipe(writ)
  local Link = MasterWritsCompanion.LinkFromItemId
  if writ.foodItemId then
    local recipe = MasterWritsCompanion.Recipes.Of(writ.foodItemId)
    return recipe and RecipeView(recipe.ingredients, writ.eventCount or MasterWritsCompanion.Plan.ITEMS_PER_PROVISIONING_WRIT,
      recipe.yield)
  elseif writ.type == "alchemy" then
    local isPoison = MasterWritsCompanion.Alchemy.IsPoison(writ.fields[1])
    local perWrit, yield = MasterWritsCompanion.Alchemy.ITEMS_PER_WRIT, MasterWritsCompanion.Alchemy.Yield(isPoison)
    local function View(entry)
      local perCraft = { { link = Link(MasterWritsCompanion.Alchemy.SolventItemId(isPoison)), quantity = 1 } }
      for _, id in ipairs(entry.combo) do table.insert(perCraft, { link = Link(id), quantity = 1 }) end
      return RecipeView(perCraft, perWrit, yield, true)
    end
    local cheapest, atHand = MasterWritsCompanion.Plan.ReagentChoices(MasterWritsCompanion.Alchemy.EffectKeyOf(writ),
      math.ceil(perWrit / yield))
    if not cheapest then return nil end
    return View(cheapest), atHand and atHand ~= cheapest and View(atHand) or nil
  elseif writ.type == "enchanting" then
    local spec = MasterWritsCompanion.Enchanting.Recipe(writ)
    if not spec then return nil end
    local perCraft = {}
    for _, id in ipairs(spec.runes) do table.insert(perCraft, { link = Link(id), quantity = 1 }) end
    return RecipeView(perCraft, 1, 1)
  end
  local perItem = {}
  for _, link in ipairs({ MasterWritsCompanion.KeyItems.StyleMaterial(writ.fields[6]) or false,
      MasterWritsCompanion.KeyItems.TraitStone(writ.fields[5]) or false }) do
    if link then table.insert(perItem, { link = link, quantity = 1 }) end
  end
  for _, material in ipairs(MasterWritsCompanion.Gear.Materials(writ.type, writ.fields)) do
    table.insert(perItem, { link = Link(material.itemId), quantity = material.quantity })
  end
  return #perItem > 0 and RecipeView(perItem, 1, 1) or nil
end

-- The same, food included: its recipe not learned.
function MasterWritsCompanion.Plan.CraftProblem(writ)
  if writ.foodItemId then
    local recipe = MasterWritsCompanion.Recipes.Of(writ.foodItemId)
    return not (recipe and recipe.known) and L.PROBLEM_RECIPE_UNKNOWN or nil
  end
  return MasterWritsCompanion.Plan.WritProblem(writ)
end

-- A group with nothing left to do (history only): row display and item key only, nothing computed.
local function FillHistory(group)
  local writ = group.writs[1]
  local fields = writ.fields
  group.crafts, group.produce, group.slots = 0, 0, 0
  if group.type == "provisioning" then
    local foodLink = MasterWritsCompanion.LinkFromItemId(writ.foodItemId or 0)
    local isDrink = GetItemLinkItemType(foodLink) == ITEMTYPE_DRINK
    group.name = MasterWritsCompanion.ItemName(foodLink)
    group.quality = GetItemLinkFunctionalQuality(foodLink)
    group.typeLabel = isDrink and L.TYPE_DRINK or L.TYPE_FOOD
    group.typeIcon = isDrink and DRINK_ICON or FOOD_ICON
  elseif group.type == "alchemy" then
    local isPoison = MasterWritsCompanion.Alchemy.IsPoison(fields[1])
    group.isPoison = isPoison
    group.effectKey = MasterWritsCompanion.Alchemy.EffectKeyOf(writ)
    group.name = MasterWritsCompanion.Alchemy.WritPotionName(group.link)
    group.effectOrder = MasterWritsCompanion.Alchemy.EffectOrder(group.effectKey)
    group.quality = GetItemLinkFunctionalQuality(group.link)
    group.typeLabel = isPoison and L.TYPE_POISON or L.TYPE_POTION
    group.typeIcon = MasterWritsCompanion.Alchemy.IconFor(isPoison, group.effectKey)
      or (GetItemLinkInfo(isPoison and SAMPLE_POISON_LINK or SAMPLE_POTION_LINK))
  elseif group.type == "enchanting" then
    local text = GenerateMasterWritBaseText(group.link)
    local spec = MasterWritsCompanion.Enchanting.Recipe(writ)
    local glyphLink = MasterWritsCompanion.LinkFromItemId(fields[1])
    group.indexKey = spec and spec.indexKey
    group.name = MasterWritsCompanion.WritItemName(text, L.GEAR_NAME_PATTERN)
    group.typeLabel = GLYPH_LABEL[GetItemLinkItemType(glyphLink)] or L.TYPE_GLYPH
    group.typeIcon = (GetItemLinkInfo(glyphLink))
    group.quality = spec and spec.quality or GetItemLinkFunctionalQuality(group.link)
  else
    group.setName = MasterWritsCompanion.CapitalFirst(zo_strformat("<<1>>", GetItemSetName(fields[4])))
    group.styleName = fields[6] > 0 and zo_strformat("<<1>>", GetItemStyleName(fields[6])) or nil
    group.traitName = zo_strformat("<<1>>", GetString("SI_ITEMTRAITTYPE", fields[5]))
    group.styled = fields[6] > 0
    group.indexKey = MasterWritsCompanion.Gear.WritKey(writ)
    group.name = MasterWritsCompanion.GearDisplayName(MasterWritsCompanion.Gear.ItemName(group.link))
    group.typeLabel = GEAR_LABEL[group.type]
    group.typeIcon = GEAR_ICON[group.type]
    group.quality = fields[3] >= 1 and fields[3] <= 5 and fields[3] or GetItemLinkFunctionalQuality(group.link)
  end
end

-- Ingredients are shared between recipes, so sufficiency and cost must be computed on the sum.
-- With includeDone, materials already fully spent on crafted items are kept too (session totals).
function MasterWritsCompanion.Plan.Materials(groups, includeDone)
  local byId, materials = {}, {}
  for _, group in ipairs(groups) do
    for _, ingredient in ipairs(group.ingredients) do
      if ingredient.need > 0 or (includeDone and (ingredient.total or 0) > 0) then
        local id = GetItemLinkItemId(ingredient.link)
        local material = byId[id]
        if not material then
          local price = PriceOf(ingredient.link)
          material = {
            link = ingredient.link, kind = ingredient.kind or "Base", craft = group.type, craftOrder = TYPE_ORDER[group.type],
            need = 0, have = ingredient.have, price = price, total = 0, used = 0,
            key = MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(id)), groups = {},
          }
          byId[id] = material
          table.insert(materials, material)
        end
        material.need = material.need + ingredient.need
        material.total = material.total + (ingredient.total or 0)
        material.used = material.used + (ingredient.used or 0)
        if TYPE_ORDER[group.type] < material.craftOrder then
          material.craft, material.craftOrder = group.type, TYPE_ORDER[group.type]
        end
        table.insert(material.groups, group)
      end
    end
  end
  for _, material in ipairs(materials) do
    material.short = material.have < material.need
    material.cost = (material.price or 0) * material.need
    material.totalCost = (material.price or 0) * material.total
  end
  table.sort(materials, function(a, b) return a.cost > b.cost end)
  return materials
end

-- Adds what handed-in writs took (from the session journal) to a session totals list, for the given crafts.
function MasterWritsCompanion.Plan.AddSpent(materials, crafts)
  local byId = {}
  for _, material in ipairs(materials) do
    byId[GetItemLinkItemId(material.link)] = material
  end
  local _, _, spent = MasterWritsCompanion.Journal.Completed()
  for id, entry in pairs(spent) do
    if not crafts or crafts[entry.craft] then
      local material = byId[id]
      if not material then
        local price = PriceOf(entry.link)
        material = {
          link = entry.link, kind = entry.kind, craft = entry.craft, craftOrder = TYPE_ORDER[entry.craft] or 99,
          need = 0, have = Owned(entry.link), price = price, total = 0, used = 0, cost = 0,
          key = MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(id)), groups = {},
        }
        byId[id] = material
        table.insert(materials, material)
      end
      material.total = material.total + entry.amount
      material.used = material.used + entry.amount
      material.totalCost = (material.price or 0) * material.total
    end
  end
  return materials
end

function MasterWritsCompanion.Plan.Shortages(materials)
  local short = {}
  for _, material in ipairs(materials) do
    if material.short then
      table.insert(short, material)
    end
  end
  return short
end

local function SourceBags()
  local bags = {}
  if MasterWritsCompanion.sv.includeBag then
    table.insert(bags, BAG_BACKPACK)
  end
  if MasterWritsCompanion.sv.includeBank then
    table.insert(bags, BAG_BANK)
    table.insert(bags, BAG_SUBSCRIBER_BANK)
  end
  return bags
end

local function CompareGroups(a, b)
  if a.type ~= b.type then return TYPE_ORDER[a.type] < TYPE_ORDER[b.type] end
  if a.writCount ~= b.writCount then return a.writCount > b.writCount end
  return a.name < b.name
end

-- Writs that would spend a material from Keep materials, unless everything they ask for is crafted already.
local function MarkKept(group)
  group.kept = nil
  if (group.have or 0) >= group.writCount * (group.perWrit or 1) then return end
  local seen = {}
  for _, ingredient in ipairs(group.ingredients) do
    local id = GetItemLinkItemId(ingredient.link)
    if not seen[id] and MasterWritsCompanion.KeyItems.IsEnabled(MasterWritsCompanion.KeyItems.ItemKey(id)) then
      seen[id] = true
      group.kept = group.kept or {}
      table.insert(group.kept, ingredient.link)
    end
  end
end

-- The plan has one part per craft, recomputed only when its writs or an item of its craft changed. Anything
-- uncertain marks every part changed (slower, never wrong). MasterWritsCompanion.Plan.Invalidate marks all.
local cachedPlan
local craftParts = {}
local dirtyCrafts, allDirty = {}, true
local GEAR_CRAFTS = { "blacksmithing", "clothier", "woodworking", "jewelry" }
local ALL_CRAFTS = { "blacksmithing", "clothier", "woodworking", "jewelry", "alchemy", "enchanting", "provisioning" }

function MasterWritsCompanion.Plan.Invalidate()
  allDirty, cachedPlan = true, nil
end

local function MarkDirty(crafts)
  for _, craft in ipairs(crafts) do
    dirtyCrafts[craft] = true
    cachedPlan = nil
  end
end

-- Only these crafts changed: only their parts are recomputed.
MasterWritsCompanion.Plan.MarkDirty = MarkDirty

-- Writs or their state may have changed: parts with the same signature are kept.
function MasterWritsCompanion.Plan.Touch()
  cachedPlan = nil
end

-- Item type -> the crafts it matters to. Any type not listed matters to none.
local CRAFTS_BY_ITEM_TYPE = {}
local function Matters(crafts, typeNames)
  for _, name in ipairs(typeNames) do
    if _G[name] then
      CRAFTS_BY_ITEM_TYPE[_G[name]] = crafts
    end
  end
end
Matters({ "alchemy" }, { "ITEMTYPE_POTION", "ITEMTYPE_POISON", "ITEMTYPE_REAGENT", "ITEMTYPE_POTION_BASE",
  "ITEMTYPE_POISON_BASE" })
Matters({ "enchanting" }, { "ITEMTYPE_GLYPH_ARMOR", "ITEMTYPE_GLYPH_WEAPON", "ITEMTYPE_GLYPH_JEWELRY",
  "ITEMTYPE_ENCHANTING_RUNE_ASPECT", "ITEMTYPE_ENCHANTING_RUNE_ESSENCE", "ITEMTYPE_ENCHANTING_RUNE_POTENCY" })
Matters({ "provisioning" }, { "ITEMTYPE_FOOD", "ITEMTYPE_DRINK", "ITEMTYPE_INGREDIENT" })
-- Gear crafts share style materials and trait stones, so their materials matter to all four.
Matters(GEAR_CRAFTS, { "ITEMTYPE_WEAPON", "ITEMTYPE_ARMOR", "ITEMTYPE_BLACKSMITHING_RAW_MATERIAL",
  "ITEMTYPE_BLACKSMITHING_MATERIAL", "ITEMTYPE_BLACKSMITHING_BOOSTER", "ITEMTYPE_CLOTHIER_RAW_MATERIAL",
  "ITEMTYPE_CLOTHIER_MATERIAL", "ITEMTYPE_CLOTHIER_BOOSTER", "ITEMTYPE_WOODWORKING_RAW_MATERIAL",
  "ITEMTYPE_WOODWORKING_MATERIAL", "ITEMTYPE_WOODWORKING_BOOSTER", "ITEMTYPE_JEWELRYCRAFTING_RAW_MATERIAL",
  "ITEMTYPE_JEWELRYCRAFTING_MATERIAL", "ITEMTYPE_JEWELRYCRAFTING_BOOSTER", "ITEMTYPE_JEWELRYCRAFTING_RAW_BOOSTER",
  "ITEMTYPE_ARMOR_TRAIT", "ITEMTYPE_WEAPON_TRAIT", "ITEMTYPE_JEWELRY_TRAIT", "ITEMTYPE_JEWELRY_RAW_TRAIT",
  "ITEMTYPE_STYLE_MATERIAL", "ITEMTYPE_RAW_MATERIAL", "ITEMTYPE_CROWN_ITEM" })

-- Holiday furnishings: their materials and results matter to the stations that make them (and provisioning).
Matters({ "blacksmithing", "clothier", "woodworking", "jewelry", "provisioning" },
  { "ITEMTYPE_FURNISHING_MATERIAL", "ITEMTYPE_FURNISHING" })

-- The crafts an item matters to: a writ to its own craft (all, when its craft can't be told), materials and
-- results by their type, the Crown Mimic Stone to gear. Empty for anything else.
local NONE = {}
local function CraftsOfLink(link, itemType)
  if itemType == ITEMTYPE_MASTER_WRIT then
    local craft = MasterWritsCompanion.Writs.TypeOf(link)
    return craft and { craft } or ALL_CRAFTS
  end
  if GetItemLinkItemId(link) == MasterWritsCompanion.Gear.MIMIC_STONE_ID then return GEAR_CRAFTS end
  return CRAFTS_BY_ITEM_TYPE[itemType] or NONE
end

-- The crafts an item matters to, by its link alone.
function MasterWritsCompanion.Plan.CraftsOfItem(link)
  return CraftsOfLink(link, GetItemLinkItemType(link))
end

-- Each read slot's last item, so a removed item is still known. An unread bag marks every part changed.
local SNAPSHOT_BAGS = { [BAG_BACKPACK] = true, [BAG_BANK] = true, [BAG_SUBSCRIBER_BANK] = true }
local snapshot = {}

local function Snapshot(bag)
  local slots = {}
  for _, at in ipairs(MasterWritsCompanion.ItemSlots({ bag })) do
    local link = GetItemLink(bag, at[2], LINK_STYLE_DEFAULT)
    slots[at[2]] = CraftsOfLink(link, GetItemLinkItemType(link))
  end
  snapshot[bag] = slots
end

-- Craft bag: the slot is the item id, so what it is never changes.
local function OnCraftBagUpdate(_, _, slot)
  local link = MasterWritsCompanion.LinkFromItemId(slot)
  MarkDirty(CraftsOfLink(link, GetItemLinkItemType(link)))
end

-- The bags the plan reads (registered for those bags only).
local function OnSlotUpdate(_, bag, slot)
  local slots = snapshot[bag]
  if not slots then
    MasterWritsCompanion.Plan.Invalidate()
    return
  end
  local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
  local now = link ~= "" and CraftsOfLink(link, GetItemLinkItemType(link)) or NONE
  MarkDirty(slots[slot] or NONE)
  MarkDirty(now)
  slots[slot] = now
end
-- A craft finished at a station: that station's crafts (gear stations: all four, they share materials).
local CRAFTS_BY_STATION = {
  [CRAFTING_TYPE_ALCHEMY] = { "alchemy" }, [CRAFTING_TYPE_ENCHANTING] = { "enchanting" },
  [CRAFTING_TYPE_PROVISIONING] = { "provisioning" },
}

function MasterWritsCompanion.Plan.Init()
  -- New materials (looted, bought, withdrawn) are added on the spot (new-item events only).
  EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "OwnedLinks", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
    function(_, bag, slot)
      if not ownedLinks then return end
      local id = GetItemId(bag, slot)
      if id ~= 0 and not ownedLinks[id] then
        ownedLinks[id] = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
      end
    end)
  EVENT_MANAGER:AddFilterForEvent(MasterWritsCompanion.name .. "OwnedLinks", EVENT_INVENTORY_SINGLE_SLOT_UPDATE,
    REGISTER_FILTER_IS_NEW_ITEM, true)
  -- A quest taken or gone.
  for _, event in ipairs({ EVENT_QUEST_ADDED, EVENT_QUEST_REMOVED }) do
    EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "PlanCacheQuest" .. event, event, MasterWritsCompanion.Plan.Touch)
  end
  -- One registration per bag, filtered by the game: only items coming, going or changing.
  for bag, handler in pairs({ [BAG_BACKPACK] = OnSlotUpdate, [BAG_BANK] = OnSlotUpdate,
      [BAG_SUBSCRIBER_BANK] = OnSlotUpdate, [BAG_VIRTUAL] = OnCraftBagUpdate }) do
    local name = MasterWritsCompanion.name .. "PlanCacheSlots" .. bag
    EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, handler)
    EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_BAG_ID, bag,
      REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
  end
  EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "PlanCacheCraft", EVENT_CRAFT_COMPLETED, function(_, craftSkill)
    MarkDirty(CRAFTS_BY_STATION[craftSkill] or GEAR_CRAFTS)
  end)

  -- Rare changes of what the character knows or can do mark everything.
  for _, name in ipairs({ "EVENT_STYLE_LEARNED", "EVENT_SMITHING_TRAIT_RESEARCH_COMPLETED", "EVENT_SKILL_POINTS_CHANGED",
      "EVENT_SKILL_RANK_UPDATE", "EVENT_RECIPE_LEARNED", "EVENT_MULTIPLE_RECIPES_LEARNED" }) do
    if _G[name] then
      EVENT_MANAGER:RegisterForEvent(MasterWritsCompanion.name .. "PlanCache" .. name, _G[name], MasterWritsCompanion.Plan.Invalidate)
    end
  end
end

-- Everything a part's counters come from: its writs, where they are, queued or not, their quest state.
local function PartSignature(writs)
  local parts = {}
  for _, writ in ipairs(writs) do
    table.insert(parts, string.format("%s:%s:%s:%s", writ.uid or "?", writ.state or "", tostring(writ.bag),
      MasterWritsCompanion.Session.IsExcluded(writ.uid) and "x" or ""))
  end
  table.sort(parts)
  return table.concat(parts, ",")
end

local BuildPlan

function MasterWritsCompanion.Plan.Build()
  if not cachedPlan then
    cachedPlan = MasterWritsCompanion.Timed("plan build", BuildPlan)
  end
  return cachedPlan
end

-- The groups of one craft's writs, counted and worked out.
local function BuildPart(craftWrits)
  local groups, byKey = {}, {}
  for _, writ in ipairs(craftWrits) do
    local group = byKey[writ.key]
    if not group then
      group = {
        type = writ.type, typeOrder = TYPE_ORDER[writ.type], key = writ.key, link = writ.link, writs = {},
        event = writ.event,
        writCount = 0, selectedCount = 0, inBag = 0, inBank = 0, vouchers = 0,
        inventoryCount = 0, queued = 0, queuedVouchers = 0,
        activeCount = 0, activeVouchers = 0, completedCount = 0, completedVouchers = 0, closedCount = 0,
        ingredients = {}, shortIngredients = {},
      }
      byKey[writ.key] = group
      table.insert(groups, group)
    end
    table.insert(group.writs, writ)
    group.voucherMin = math.min(group.voucherMin or writ.vouchers, writ.vouchers)
    group.voucherMax = math.max(group.voucherMax or writ.vouchers, writ.vouchers)
    if not writ.state then
      group.inventoryCount = group.inventoryCount + 1
      group.writCount = group.writCount + 1
      if writ.bag == BAG_BACKPACK then
        group.inBag = group.inBag + 1
      else
        group.inBank = group.inBank + 1
      end
      if not MasterWritsCompanion.Session.IsExcluded(writ.uid) then
        group.queued = group.queued + 1
        group.queuedVouchers = group.queuedVouchers + writ.vouchers
        group.selectedCount = group.selectedCount + 1
        group.vouchers = group.vouchers + writ.vouchers
      end
    elseif writ.state == "active" then
      group.activeCount = group.activeCount + 1
      group.activeVouchers = group.activeVouchers + writ.vouchers
      group.writCount = group.writCount + 1
      group.selectedCount = group.selectedCount + 1
      group.vouchers = group.vouchers + writ.vouchers
    elseif writ.state == "completed" then
      group.completedCount = group.completedCount + 1
      group.completedVouchers = group.completedVouchers + writ.vouchers
    else
      group.closedCount = group.closedCount + 1
      group.closedState = writ.state
    end
  end

  local potionIndex, glyphIndex, gearIndex, links
  local foodTaken = {}
  -- Open quests first: crafted items that several kinds of writs could take are theirs.
  local order = {}
  for _, active in ipairs({ true, false }) do
    for _, group in ipairs(groups) do
      if (group.activeCount > 0) == active then table.insert(order, group) end
    end
  end
  for _, group in ipairs(order) do
    if group.selectedCount == 0 and group.inventoryCount == 0 then
      FillHistory(group)
    elseif group.type == "provisioning" or (group.event and group.type ~= "alchemy") then
      FillProvisioning(group, foodTaken)
    elseif group.type == "alchemy" then
      potionIndex = potionIndex or MasterWritsCompanion.Alchemy.PotionIndex()
      links = links or OwnedLinks()
      FillAlchemy(group, potionIndex, links)
    elseif group.type == "enchanting" then
      glyphIndex = glyphIndex or MasterWritsCompanion.Enchanting.GlyphIndex()
      links = links or OwnedLinks()
      FillEnchanting(group, glyphIndex, links)
    else
      gearIndex = gearIndex or MasterWritsCompanion.Gear.Index()
      FillGear(group, gearIndex)
    end
    if group.event then
      group.typeIcon, group.typeLabel = EVENT_ICON[group.event], EVENT_LABEL[group.event]
      -- Winter charity writs: the writ's own quality, not the item's (plain for them): an Imperial writ (epic)
      -- stands apart from the other two. Witches Festival writs keep their item's, like master writs.
      if group.event ~= "witches" then group.quality = GetItemLinkFunctionalQuality(group.link) end
      -- The list shows how many the writ asks for; the item's own name stays apart (crafting progress counts its own).
      group.itemName = group.name
      group.name = string.format("%s ×%d", group.name or "?", group.perWrit or 0)
    end
    MarkKept(group)
    -- Stats: market value of everything the queued writs take, and of the part already in finished items.
    -- And one writ's materials, for gold per voucher (nil without prices or materials).
    group.materialCost, group.readyMaterialCost = 0, 0
    local perWrit, priced, unpriced = 0, false, false
    for _, ingredient in ipairs(group.ingredients) do
      local price = PriceOf(ingredient.link)
      priced = priced or price ~= nil
      unpriced = unpriced or price == nil
      price = price or 0
      group.materialCost = group.materialCost + (ingredient.total or 0) * price
      group.readyMaterialCost = group.readyMaterialCost + (ingredient.used or 0) * price
      perWrit = perWrit + (ingredient.perWrit or 0) * price
    end
    group.costPerWrit = priced and perWrit or nil
    -- Only "at least": some material has no price.
    group.costPartial = priced and unpriced
  end
  MarkShort(groups)
  return groups
end

BuildPlan = function()
  -- Bag writs plus journal writs whose quest the addon started. Planning counts cover writs still to hand in
  -- (queued bag writs + active quests); "queued" and "inventoryCount" are bag writs only.
  for bag in pairs(SNAPSHOT_BAGS) do
    if not snapshot[bag] then Snapshot(bag) end
  end
  local writs, inBags = MasterWritsCompanion.Writs.Scan(SourceBags()), {}
  for _, writ in ipairs(writs) do
    inBags[writ.uid] = true
    if not writ.event then
      MasterWritsCompanion.Journal.RememberWrit(writ)
    end
  end
  -- A just-used writ may still show in the bag: it counts once. An acceptance is dropped only when its writ
  -- is seen again.
  MasterWritsCompanion.Journal.ForgetUnused(inBags)
  for _, writ in ipairs(MasterWritsCompanion.Journal.Writs()) do
    if not inBags[writ.uid] then
      table.insert(writs, writ)
    end
  end
  if MasterWritsCompanion.sv.showEvent then
    for _, writ in ipairs(MasterWritsCompanion.Journal.EventQuestWrits()) do
      table.insert(writs, writ)
    end
  end

  -- One part per craft, worked out again only when its writs or an item of its craft changed.
  local byCraft = {}
  for _, writ in ipairs(writs) do
    byCraft[writ.type] = byCraft[writ.type] or {}
    table.insert(byCraft[writ.type], writ)
  end
  local groups = {}
  for craft, craftWrits in pairs(byCraft) do
    local signature = PartSignature(craftWrits)
    local part = craftParts[craft]
    if allDirty or dirtyCrafts[craft] or not part or part.signature ~= signature then
      part = { signature = signature, groups = BuildPart(craftWrits) }
      craftParts[craft] = part
    end
    for _, group in ipairs(part.groups) do
      table.insert(groups, group)
    end
  end
  for craft in pairs(craftParts) do
    if not byCraft[craft] then craftParts[craft] = nil end
  end
  allDirty, dirtyCrafts = false, {}

  -- Unknown style or recipe: nothing to craft until it's learned, so such writs start skipped.
  local newlySkipped = false
  for _, group in ipairs(groups) do
    if AUTO_SKIP_PROBLEMS[group.problem] then
      for _, writ in ipairs(group.writs) do
        if not writ.state then
          newlySkipped = MasterWritsCompanion.Session.AutoSkip(writ.uid) or newlySkipped
        end
      end
    end
  end
  if newlySkipped then
    zo_callLater(MasterWritsCompanion.Marks.Refresh, 0)
    return BuildPlan()
  end
  table.sort(groups, CompareGroups)

  local materials = MasterWritsCompanion.Plan.Materials(groups)
  return { groups = groups, materials = materials, shortages = MasterWritsCompanion.Plan.Shortages(materials) }
end

-- Largest number of this group's writs that the owned ingredients can cover on their own.
function MasterWritsCompanion.Plan.MaxAffordable(group)
  local recipe = group.recipe
  if not recipe or not recipe.known then return 0 end
  local perWrit = group.perWrit
  for count = group.writCount, 1, -1 do
    local crafts = math.ceil(math.max(0, count * perWrit - group.have) / recipe.yield)
    local enough = true
    for i, ingredient in ipairs(recipe.ingredients) do
      if ingredient.quantity * crafts > group.ingredients[i].have then
        enough = false
        break
      end
    end
    if enough then return count end
  end
  return 0
end

function MasterWritsCompanion.Plan.Totals(groups)
  local t = {
    writs = 0, vouchers = 0, ready = 0, crafts = 0, items = 0, slots = 0,
    readyVouchers = 0, materials = 0, readyMaterials = 0, trackedWrits = 0, completed = 0,
  }
  for _, group in ipairs(groups) do
    t.completed = t.completed + (group.completedCount or 0)
    local ready = group.ready or 0
    -- Only writs whose crafted items the addon can count take part in the progress figure.
    if group.ready then
      t.trackedWrits = t.trackedWrits + group.selectedCount
    end
    t.writs = t.writs + group.selectedCount
    t.vouchers = t.vouchers + group.vouchers
    t.ready = t.ready + ready
    if group.selectedCount > 0 then
      t.readyVouchers = t.readyVouchers + group.vouchers * ready / group.selectedCount
    end
    t.materials = t.materials + (group.materialCost or 0)
    t.readyMaterials = t.readyMaterials + (group.readyMaterialCost or 0)
    t.crafts = t.crafts + group.crafts
    t.items = t.items + group.produce
    t.slots = t.slots + (group.slots or 0)
  end
  t.bagSize = GetBagSize(BAG_BACKPACK)
  t.used = t.bagSize - GetNumBagFreeSlots(BAG_BACKPACK)
  t.usedAfter = t.used + t.slots
  return t
end
