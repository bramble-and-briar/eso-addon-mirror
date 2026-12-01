local MasterWritsCompanion = MasterWritsCompanion
local L = MasterWritsCompanion.L
MasterWritsCompanion.Alchemy = {
  ITEMS_PER_WRIT = 16,
  STACK_SIZE = 100,
  REQUIRED_CP = 150,
}

-- Chemistry passive: +1 potion per rank (ALCHEMY_CREATE_EXTRA, up to 3); poisons yield four times as many.
local CHEMISTRY_MAX = 3
local POISONS_PER_POTION = 4

function MasterWritsCompanion.Alchemy.IsChemistryBelowMax()
  local extra = MasterWritsCompanion.SkillBonus("NON_COMBAT_BONUS_ALCHEMY_CREATE_EXTRA")
  return extra ~= nil and extra < CHEMISTRY_MAX
end

-- If the bonus can't be read, assume it is maxed; the post-craft check catches a wrong guess.
function MasterWritsCompanion.Alchemy.Yield(isPoison)
  local potions = 1 + (MasterWritsCompanion.SkillBonus("NON_COMBAT_BONUS_ALCHEMY_CREATE_EXTRA") or CHEMISTRY_MAX)
  return isPoison and potions * POISONS_PER_POTION or potions
end

local POISON_SOLVENT_CODE = 239
local SOLVENT_ITEM_ID = { potion = 64501, poison = 75365 } -- Lorkhan's Tears, Alkahest
-- Potion links store their effects in this field, one effect id per byte.
local POTION_EFFECTS_FIELD = 24
local RESULT_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }

-- Effects that cancel each other out when both are active.
local OPPOSITE_PAIRS = {
  { 1, 2 }, { 3, 4 }, { 5, 6 }, { 7, 8 }, { 9, 10 }, { 11, 12 }, { 15, 16 }, { 19, 20 }, { 21, 22 },
  { 23, 24 }, { 25, 26 }, { 27, 28 }, { 29, 30 }, { 31, 32 }, { 33, 34 }, { 35, 36 }, { 37, 38 },
}

-- Reagent item id -> its four effects in game order. Kept as data: the game hides undiscovered traits.
local REAGENTS = {
  [30148] = { 4, 34, 1, 22 },    -- Blue Entoloma
  [30149] = { 10, 2, 35, 6 },    -- Stinkhorn
  [30151] = { 2, 4, 6, 20 },     -- Emetic Russula
  [30152] = { 8, 2, 11, 4 },     -- Violet Coprinus
  [30153] = { 36, 23, 22, 19 },  -- Namira's Rot
  [30154] = { 36, 4, 7, 21 },    -- White Cap
  [30155] = { 6, 1, 24, 12 },    -- Luminous Russula
  [30156] = { 12, 6, 9, 36 },    -- Imp Stool
  [30157] = { 5, 11, 34, 23 },   -- Blessed Thistle
  [30158] = { 35, 3, 8, 15 },    -- Lady's Smock
  [30159] = { 15, 24, 21, 19 },  -- Wormwood
  [30160] = { 7, 1, 37, 3 },     -- Bugloss
  [30161] = { 3, 11, 2, 21 },    -- Corn Flower
  [30162] = { 11, 5, 10, 15 },   -- Dragonthorn
  [30163] = { 9, 1, 12, 5 },     -- Mountain Flower
  [30164] = { 1, 3, 5, 19 },     -- Columbine
  [30165] = { 2, 16, 22, 34 },   -- Nirnroot
  [30166] = { 1, 15, 20, 33 },   -- Water Hyacinth
  [77581] = { 10, 16, 21, 37 },  -- Torchbug Thorax
  [77583] = { 8, 9, 25, 29 },    -- Beetle Scuttle
  [77584] = { 24, 22, 33, 30 },  -- Spider Egg
  [77585] = { 1, 33, 27, 29 },   -- Butterfly Wing
  [77587] = { 6, 26, 28, 29 },   -- Fleshfly Larva
  [77589] = { 38, 23, 26, 27 },  -- Scrib Jelly
  [77590] = { 2, 25, 28, 30 },   -- Nightshade
  [77591] = { 7, 9, 25, 30 },    -- Mudcrab Chitin
  [139019] = { 37, 23, 29, 25 }, -- Powdered Mother of Pearl
  [139020] = { 7, 24, 26, 30 },  -- Clam Gall
  [150669] = { 32, 4, 38, 21 },  -- Chaurus Egg
  [150670] = { 32, 2, 3, 25 },   -- Vile Coagulant
  [150671] = { 3, 16, 31, 23 },  -- Dragon Rheum
  [150672] = { 32, 35, 28, 1 },  -- Crimson Nirnroot
  [150731] = { 27, 5, 31, 30 },  -- Dragon's Blood
  [150789] = { 31, 26, 22, 29 }, -- Dragon's Bile
  [224357] = { 31, 11, 37, 33 }, -- Cultivated Cryptpods
  [224358] = { 30, 34, 12, 20 }, -- Daedra-Blood Maggots
  [224359] = { 31, 5, 35, 21 },  -- Fossilized Verminous Bones
  [224360] = { 38, 34, 30, 8 },  -- Winter's Grave Tongue
}

local OPPOSITE = {}
for _, pair in ipairs(OPPOSITE_PAIRS) do
  OPPOSITE[pair[1]] = pair[2]
  OPPOSITE[pair[2]] = pair[1]
end

local REAGENT_IDS = {}
for id in pairs(REAGENTS) do
  table.insert(REAGENT_IDS, id)
end
table.sort(REAGENT_IDS)

function MasterWritsCompanion.Alchemy.ReagentIds()
  return REAGENT_IDS
end

function MasterWritsCompanion.Alchemy.ReagentEffects(itemId)
  return REAGENTS[itemId]
end

function MasterWritsCompanion.Alchemy.IsPoison(solventCode)
  return solventCode == POISON_SOLVENT_CODE
end

function MasterWritsCompanion.Alchemy.SolventItemId(isPoison)
  return isPoison and SOLVENT_ITEM_ID.poison or SOLVENT_ITEM_ID.potion
end

-- Canonical, order-independent identifier for a set of effects.
function MasterWritsCompanion.Alchemy.EffectKey(effects)
  local sorted = {}
  for _, effect in ipairs(effects) do
    if effect and effect > 0 then
      table.insert(sorted, effect)
    end
  end
  table.sort(sorted)
  return table.concat(sorted, ",")
end

-- An effect is active when two reagents share it and none has its opposite (one opposite cancels it).
local function ResultKey(reagentIds)
  local counts = {}
  for _, id in ipairs(reagentIds) do
    for _, effect in ipairs(REAGENTS[id]) do
      counts[effect] = (counts[effect] or 0) + 1
    end
  end
  local result = {}
  for effect, count in pairs(counts) do
    if count >= 2 and not counts[OPPOSITE[effect]] then
      table.insert(result, effect)
    end
  end
  return MasterWritsCompanion.Alchemy.EffectKey(result)
end
MasterWritsCompanion.Alchemy.ResultKey = ResultKey

-- Every 2-3 reagent combination per effect set, computed once on first use.
local comboIndex

-- Without the Laboratory Use passive a third reagent can't be added: only pairs are usable then.
function MasterWritsCompanion.Alchemy.HasLaboratoryUse()
  local thirdSlot = MasterWritsCompanion.SkillBonus("NON_COMBAT_BONUS_ALCHEMY_THIRD_SLOT")
  return thirdSlot == nil or thirdSlot >= 1
end

-- The combinations the character can use (see HasLaboratoryUse).
function MasterWritsCompanion.Alchemy.UsableCombos(effectKey)
  local combos = MasterWritsCompanion.Alchemy.Combos(effectKey)
  if MasterWritsCompanion.Alchemy.HasLaboratoryUse() then return combos end
  local twoReagents = {}
  for _, combo in ipairs(combos) do
    if #combo == 2 then
      table.insert(twoReagents, combo)
    end
  end
  return twoReagents
end

function MasterWritsCompanion.Alchemy.Combos(effectKey)
  if not comboIndex then
    comboIndex = {}
    local function Add(combo)
      local key = ResultKey(combo)
      if key ~= "" then
        comboIndex[key] = comboIndex[key] or {}
        table.insert(comboIndex[key], combo)
      end
    end
    local count = #REAGENT_IDS
    for i = 1, count do
      for j = i + 1, count do
        local a, b = REAGENT_IDS[i], REAGENT_IDS[j]
        Add({ a, b })
        for k = j + 1, count do
          Add({ a, b, REAGENT_IDS[k] })
        end
      end
    end
  end
  return comboIndex[effectKey] or {}
end

local function PotionKey(link)
  local value = tonumber(({ ZO_LinkHandler_ParseLink(link) })[POTION_EFFECTS_FIELD]) or 0
  return MasterWritsCompanion.Alchemy.EffectKey({ value % 256, math.floor(value / 256) % 256, math.floor(value / 65536) % 256 })
end

-- The same three effects always make the same potion, whatever the reagents and their order: a potion is told
-- by its type and its effects, read from its link (potions and poisons share effect ids), in any language.
function MasterWritsCompanion.Alchemy.IndexKey(isPoison, effectKey)
  return (isPoison and "poison:" or "potion:") .. effectKey
end

-- Icon per potion kind, from potions seen (a link rebuilt from an id has no icon).
local function RememberItem(link, isPoison)
  local icon = GetItemLinkInfo(link)
  if not icon or icon == "" then return end
  MasterWritsCompanion.sv.potionIcons = MasterWritsCompanion.sv.potionIcons or {}
  MasterWritsCompanion.sv.potionIcons[MasterWritsCompanion.Alchemy.IndexKey(isPoison, PotionKey(link))] = icon
end

-- The icon of the potion with these effects, or nil until one has been seen.
function MasterWritsCompanion.Alchemy.IconFor(isPoison, effectKey)
  return MasterWritsCompanion.sv.potionIcons and MasterWritsCompanion.sv.potionIcons[MasterWritsCompanion.Alchemy.IndexKey(isPoison, effectKey)]
end

local function SlotOf(itemId)
  local craftBagCount = GetSlotStackSize(BAG_VIRTUAL, itemId)
  if craftBagCount > 0 then
    return BAG_VIRTUAL, itemId, craftBagCount
  end
  local bestSlot, bestCount
  for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
    if GetItemId(BAG_BACKPACK, slot) == itemId then
      local count = GetSlotStackSize(BAG_BACKPACK, slot)
      if not bestCount or count > bestCount then
        bestSlot, bestCount = slot, count
      end
    end
  end
  if bestSlot then
    return BAG_BACKPACK, bestSlot, bestCount
  end
end
MasterWritsCompanion.Alchemy.SlotOf = SlotOf

function MasterWritsCompanion.Alchemy.Permutations(items)
  if #items <= 1 then return { items } end
  local result = {}
  for i, first in ipairs(items) do
    local rest = {}
    for j, item in ipairs(items) do
      if j ~= i then table.insert(rest, item) end
    end
    for _, tail in ipairs(MasterWritsCompanion.Alchemy.Permutations(rest)) do
      table.insert(result, { first, unpack(tail) })
    end
  end
  return result
end

local function HasAll(ids)
  for _, itemId in ipairs(ids) do
    if not SlotOf(itemId) then return false end
  end
  return true
end

-- The first combination (they come ranked) whose reagents are all in the bag or craft bag, or nil.
function MasterWritsCompanion.Alchemy.FirstAtHand(combos)
  for _, combo in ipairs(combos) do
    if HasAll(combo) then return combo end
  end
end

-- Order key of an effect set ("1,3,29" -> "01,03,29"): same-name writs sort by effect ids, in any language.
function MasterWritsCompanion.Alchemy.EffectOrder(effectKey)
  return (((effectKey or ""):gsub("%d+", function(id) return string.format("%02d", tonumber(id)) end)))
end

-- "Craft a Damage Health Poison IX with the following Traits: ..." -> "Damage Health Poison IX". Shown only:
-- nothing is decided by it.
function MasterWritsCompanion.Alchemy.WritPotionName(writLink)
  local text = GenerateMasterWritBaseText(writLink) or ""
  return MasterWritsCompanion.WritItemName(text, L.ALCHEMY_NAME_PATTERN)
end

-- Index key of a writ-grade potion or poison in this slot, or nil for anything else. Worked out once per link.
local keyByLink = {}

function MasterWritsCompanion.Alchemy.SlotIndexKey(bag, slot)
  local itemType = GetItemType(bag, slot)
  if itemType ~= ITEMTYPE_POTION and itemType ~= ITEMTYPE_POISON then return nil end
  if not MasterWritsCompanion.IsMine(bag, slot) then return nil end
  local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
  local known = keyByLink[link]
  if known == nil then
    known = false
    if GetItemLinkRequiredChampionPoints(link) >= MasterWritsCompanion.Alchemy.REQUIRED_CP then
      RememberItem(link, itemType == ITEMTYPE_POISON)
      known = MasterWritsCompanion.Alchemy.IndexKey(itemType == ITEMTYPE_POISON, PotionKey(link))
    end
    keyByLink[link] = known
  end
  return known or nil
end

local POTION_TYPES = { [ITEMTYPE_POTION] = true, [ITEMTYPE_POISON] = true }

-- One pass over the bags: index key -> { bag = n, bank = n } for writ-grade potions and poisons.
function MasterWritsCompanion.Alchemy.PotionIndex()
  local index = {}
  for _, at in ipairs(MasterWritsCompanion.ItemSlots(RESULT_BAGS, POTION_TYPES)) do
    local bag, slot = at[1], at[2]
    local key = MasterWritsCompanion.Alchemy.SlotIndexKey(bag, slot)
    if key then
      local entry = index[key] or { bag = 0, bank = 0 }
      index[key] = entry
      if bag == BAG_BACKPACK then
        entry.bag = entry.bag + GetSlotStackSize(bag, slot)
      else
        entry.bank = entry.bank + GetSlotStackSize(bag, slot)
      end
    end
  end
  return index
end

function MasterWritsCompanion.Alchemy.CountResults(group)
  local entry = MasterWritsCompanion.Alchemy.PotionIndex()[MasterWritsCompanion.Alchemy.IndexKey(group.isPoison, group.effectKey)]
  return entry and (entry.bag + entry.bank) or 0
end

function MasterWritsCompanion.Alchemy.EffectKeyOf(writ)
  return MasterWritsCompanion.Alchemy.EffectKey({ writ.fields[2], writ.fields[3], writ.fields[4] })
end
