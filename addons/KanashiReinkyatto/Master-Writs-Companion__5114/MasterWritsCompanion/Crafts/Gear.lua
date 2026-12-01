local MasterWritsCompanion = MasterWritsCompanion
-- Blacksmithing, clothing, woodworking and jewelry writs: recognising finished items and their materials.
-- Writ task fields: 1 item code, 2 material code, 3 quality, 4 set id, 5 trait type, 6 style id (0 for jewelry).
MasterWritsCompanion.Gear = {
  ITEMS_PER_WRIT = 1,
  STACK_SIZE = 1,
  REQUIRED_CP = 150,
  -- Crown Mimic Stone: used only for writs the player switched to it.
  MIMIC_STONE_ID = 71668,
}

local GEAR_ITEM_TYPES = { [ITEMTYPE_WEAPON] = true, [ITEMTYPE_ARMOR] = true }
local RESULT_BAGS = { BAG_BACKPACK, BAG_BANK, BAG_SUBSCRIBER_BANK }

-- Crafted items are named after the set, so they are matched by kind: weapon type, armor weight + slot,
-- or jewelry slot. Light chests (robe, jerkin) differ only by icon.
local function WeaponKind(weaponType)
  return "w" .. weaponType
end

local function ArmorKind(armorType, equipType, cut)
  return string.format("a%d:%d%s", armorType, equipType, cut and (":" .. cut) or "")
end

local function JewelryKind(equipType)
  return "j" .. equipType
end

local H, M, L = ARMORTYPE_HEAVY, ARMORTYPE_MEDIUM, ARMORTYPE_LIGHT
-- Writ field 1 (item code) -> kind.
local ITEM_KIND = {
  [53] = WeaponKind(WEAPONTYPE_AXE), [56] = WeaponKind(WEAPONTYPE_HAMMER), [59] = WeaponKind(WEAPONTYPE_SWORD),
  [68] = WeaponKind(WEAPONTYPE_TWO_HANDED_AXE), [67] = WeaponKind(WEAPONTYPE_TWO_HANDED_SWORD),
  [69] = WeaponKind(WEAPONTYPE_TWO_HANDED_HAMMER), [62] = WeaponKind(WEAPONTYPE_DAGGER),
  [46] = ArmorKind(H, EQUIP_TYPE_CHEST), [50] = ArmorKind(H, EQUIP_TYPE_FEET), [52] = ArmorKind(H, EQUIP_TYPE_HAND),
  [44] = ArmorKind(H, EQUIP_TYPE_HEAD), [49] = ArmorKind(H, EQUIP_TYPE_LEGS), [47] = ArmorKind(H, EQUIP_TYPE_SHOULDERS),
  [48] = ArmorKind(H, EQUIP_TYPE_WAIST),
  [28] = ArmorKind(L, EQUIP_TYPE_CHEST, "robe"), [75] = ArmorKind(L, EQUIP_TYPE_CHEST, "shirt"),
  [32] = ArmorKind(L, EQUIP_TYPE_FEET), [34] = ArmorKind(L, EQUIP_TYPE_HAND), [26] = ArmorKind(L, EQUIP_TYPE_HEAD),
  [31] = ArmorKind(L, EQUIP_TYPE_LEGS), [29] = ArmorKind(L, EQUIP_TYPE_SHOULDERS), [30] = ArmorKind(L, EQUIP_TYPE_WAIST),
  [37] = ArmorKind(M, EQUIP_TYPE_CHEST), [41] = ArmorKind(M, EQUIP_TYPE_FEET), [43] = ArmorKind(M, EQUIP_TYPE_HAND),
  [35] = ArmorKind(M, EQUIP_TYPE_HEAD), [40] = ArmorKind(M, EQUIP_TYPE_LEGS), [38] = ArmorKind(M, EQUIP_TYPE_SHOULDERS),
  [39] = ArmorKind(M, EQUIP_TYPE_WAIST),
  [70] = WeaponKind(WEAPONTYPE_BOW), [72] = WeaponKind(WEAPONTYPE_FIRE_STAFF), [73] = WeaponKind(WEAPONTYPE_FROST_STAFF),
  [74] = WeaponKind(WEAPONTYPE_LIGHTNING_STAFF), [71] = WeaponKind(WEAPONTYPE_HEALING_STAFF), [65] = WeaponKind(WEAPONTYPE_SHIELD),
  [24] = JewelryKind(EQUIP_TYPE_RING), [18] = JewelryKind(EQUIP_TYPE_NECK),
}

-- Item code -> research line and station pattern (they differ for clothing and woodworking).
local BS_CODES = { 53, 56, 59, 68, 69, 67, 62, 46, 50, 52, 44, 49, 47, 48 } -- axe … dagger, cuirass … girdle
local CL_CODES = { 28, 75, 32, 34, 26, 31, 29, 30, 37, 41, 43, 35, 40, 38, 39 } -- robe, jerkin … sash, jack … belt
local CL_LINES = { 1, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14 }
local WW_CODES = { 70, 65, 72, 73, 74, 71 } -- bow, shield, inferno, ice, lightning, restoration (pattern order)
local WW_LINES = { 1, 6, 2, 3, 4, 5 }
local CRAFT_OF = {}
local LINE_OF, PATTERN_OF = {}, {}
for i, code in ipairs(BS_CODES) do
  CRAFT_OF[code], LINE_OF[code], PATTERN_OF[code] = CRAFTING_TYPE_BLACKSMITHING, i, i
end
for i, code in ipairs(CL_CODES) do
  CRAFT_OF[code], LINE_OF[code], PATTERN_OF[code] = CRAFTING_TYPE_CLOTHIER, CL_LINES[i], i
end
for i, code in ipairs(WW_CODES) do
  CRAFT_OF[code], LINE_OF[code], PATTERN_OF[code] = CRAFTING_TYPE_WOODWORKING, WW_LINES[i], i
end
CRAFT_OF[24], LINE_OF[24] = CRAFTING_TYPE_JEWELRYCRAFTING, 1 -- ring
CRAFT_OF[18], LINE_OF[18] = CRAFTING_TYPE_JEWELRYCRAFTING, 2 -- necklace

-- Writ item code -> the motif chapter (book page) the piece needs.
local CHAPTER_OF = {}
local function Chapter(chapter, codes)
  for _, code in ipairs(codes) do
    CHAPTER_OF[code] = chapter
  end
end
Chapter(ITEM_STYLE_CHAPTER_AXES, { 53, 68 })
Chapter(ITEM_STYLE_CHAPTER_MACES, { 56, 69 })
Chapter(ITEM_STYLE_CHAPTER_SWORDS, { 59, 67 })
Chapter(ITEM_STYLE_CHAPTER_DAGGERS, { 62 })
Chapter(ITEM_STYLE_CHAPTER_CHESTS, { 46, 28, 75, 37 })
Chapter(ITEM_STYLE_CHAPTER_BOOTS, { 50, 32, 41 })
Chapter(ITEM_STYLE_CHAPTER_GLOVES, { 52, 34, 43 })
Chapter(ITEM_STYLE_CHAPTER_HELMETS, { 44, 26, 35 })
Chapter(ITEM_STYLE_CHAPTER_LEGS, { 49, 31, 40 })
Chapter(ITEM_STYLE_CHAPTER_SHOULDERS, { 47, 29, 38 })
Chapter(ITEM_STYLE_CHAPTER_BELTS, { 48, 30, 39 })
Chapter(ITEM_STYLE_CHAPTER_BOWS, { 70 })
Chapter(ITEM_STYLE_CHAPTER_STAVES, { 72, 73, 74, 71 })
Chapter(ITEM_STYLE_CHAPTER_SHIELDS, { 65 })

-- Whether the writ's trait is researched on its item, and the item's researched trait count (nil if unknown).
function MasterWritsCompanion.Gear.TraitResearch(fields)
  local craft, line = CRAFT_OF[fields[1]], LINE_OF[fields[1]]
  if not craft then return nil end
  local known, count = false, 0
  local _, _, numTraits = GetSmithingResearchLineInfo(craft, line)
  for trait = 1, numTraits or 0 do
    local traitType, _, isKnown = GetSmithingResearchLineTraitInfo(craft, line, trait)
    if isKnown then
      count = count + 1
      if traitType == fields[5] then
        known = true
      end
    end
  end
  return known, count
end

-- Traits a set needs researched, learned from the station (the game tells it only there) and kept.
function MasterWritsCompanion.Gear.RememberSetTraits(setId, required)
  if setId and required and required > 0 then
    MasterWritsCompanion.sv.setTraits = MasterWritsCompanion.sv.setTraits or {}
    MasterWritsCompanion.sv.setTraits[setId] = required
  end
end

-- What the station said, else LibSets' data (installed with WritWorthy), else nil (checked at the station).
function MasterWritsCompanion.Gear.SetTraitsRequired(setId)
  local seen = MasterWritsCompanion.sv.setTraits and MasterWritsCompanion.sv.setTraits[setId]
  if seen then return seen end
  -- Another addon's data: used only when it is there and gives a number.
  if LibSets and type(LibSets.GetTraitsNeeded) == "function" then
    local needed = LibSets.GetTraitsNeeded(setId)
    if type(needed) == "number" then return needed end
  end
end

-- Gold quality takes 8 tempers per item at full improvement skill and many more below it.
function MasterWritsCompanion.Gear.IsImprovementMaxed(writType)
  return MasterWritsCompanion.Gear.BoostersForStep(writType, 4) <= 8
end

-- A writ's set item id is learned at the station, so robe and jerkin are told apart by id afterwards.
-- Link -> key parts, cached; cleared when an item kind is learned.
local keyPartsByLink, gradeByLink = {}, {}

function MasterWritsCompanion.Gear.RememberItemKind(itemId, kind)
  if itemId and itemId ~= 0 then
    MasterWritsCompanion.sv.gearKinds = MasterWritsCompanion.sv.gearKinds or {}
    if MasterWritsCompanion.sv.gearKinds[itemId] ~= kind then
      MasterWritsCompanion.sv.gearKinds[itemId] = kind
      keyPartsByLink = {}
    end
  end
end

function MasterWritsCompanion.Gear.KindOfLink(link)
  local remembered = MasterWritsCompanion.sv.gearKinds and MasterWritsCompanion.sv.gearKinds[GetItemLinkItemId(link)]
  if remembered then return remembered end
  local weaponType = GetItemLinkWeaponType(link)
  if weaponType ~= WEAPONTYPE_NONE then return WeaponKind(weaponType) end
  local equipType = GetItemLinkEquipType(link)
  if equipType == EQUIP_TYPE_RING or equipType == EQUIP_TYPE_NECK then return JewelryKind(equipType) end
  local armorType = GetItemLinkArmorType(link)
  local cut
  if armorType == L and equipType == EQUIP_TYPE_CHEST then
    local icon = zo_strlower((GetItemLinkInfo(link)))
    cut = icon:find("robe", 1, true) and "robe" or icon:find("shirt", 1, true) and "shirt" or "unknown"
  end
  return ArmorKind(armorType, equipType, cut)
end

function MasterWritsCompanion.Gear.WritKind(fields)
  return ITEM_KIND[fields[1]] or ("code" .. fields[1])
end

function MasterWritsCompanion.Gear.IndexKey(kind, setId, trait, style, quality)
  return string.format("gear:%s:%d:%d:%d:%d", kind, setId, trait, style, quality)
end

function MasterWritsCompanion.Gear.WritKey(writ)
  local fields = writ.fields
  return MasterWritsCompanion.Gear.IndexKey(MasterWritsCompanion.Gear.WritKind(fields), fields[4], fields[5], fields[6], fields[3])
end

-- The same key for an item, at the given quality instead of its own (used while improving).
function MasterWritsCompanion.Gear.LinkKey(link, quality)
  local parts = keyPartsByLink[link]
  if not parts then
    parts = { MasterWritsCompanion.Gear.KindOfLink(link), select(6, GetItemLinkSetInfo(link)) or 0, (GetItemLinkTraitInfo(link)),
      GetItemLinkItemStyle(link), GetItemLinkFunctionalQuality(link) }
    keyPartsByLink[link] = parts
  end
  return MasterWritsCompanion.Gear.IndexKey(parts[1], parts[2], parts[3], parts[4], quality or parts[5])
end

function MasterWritsCompanion.Gear.IsWritGrade(link)
  local grade = gradeByLink[link]
  if grade == nil then
    -- Exactly CP150: a CP160 item of the same set, trait and style doesn't satisfy the writ.
    grade = (GEAR_ITEM_TYPES[GetItemLinkItemType(link)] and IsItemLinkCrafted(link)
      and GetItemLinkRequiredChampionPoints(link) == MasterWritsCompanion.Gear.REQUIRED_CP) or false
    gradeByLink[link] = grade
  end
  return grade
end

-- Only items this character crafted count for a master writ.
function MasterWritsCompanion.Gear.IsMine(bag, slot)
  return MasterWritsCompanion.IsMine(bag, slot)
end

function MasterWritsCompanion.Gear.SlotIndexKey(bag, slot)
  if not GEAR_ITEM_TYPES[GetItemType(bag, slot)] then return nil end
  local link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
  if not MasterWritsCompanion.Gear.IsWritGrade(link) or not MasterWritsCompanion.Gear.IsMine(bag, slot) then return nil end
  return MasterWritsCompanion.Gear.LinkKey(link)
end

-- One pass over the bags: index key -> { bag = n, bank = n } for crafted writ-grade gear.
function MasterWritsCompanion.Gear.Index()
  local index = {}
  for _, at in ipairs(MasterWritsCompanion.ItemSlots(RESULT_BAGS, GEAR_ITEM_TYPES)) do
    local bag, slot = at[1], at[2]
    local key = MasterWritsCompanion.Gear.SlotIndexKey(bag, slot)
    if key then
      local entry = index[key] or { bag = 0, bank = 0 }
      index[key] = entry
      if bag == BAG_BACKPACK then
        entry.bag = entry.bag + 1
      else
        entry.bank = entry.bank + 1
      end
    end
  end
  return index
end

-- "Craft a Rubedite Dagger; Quality: ..." -> "Rubedite Dagger"
function MasterWritsCompanion.Gear.ItemName(writLink)
  local text = GenerateMasterWritBaseText(writLink) or ""
  return MasterWritsCompanion.WritItemName(text, MasterWritsCompanion.L.GEAR_NAME_PATTERN)
end

-- Whether the character knows the piece's style chapter: LibCharacterKnowledge if present, else the station
-- pattern. Nil if neither can tell.
function MasterWritsCompanion.Gear.IsStyleKnown(styleId, itemCode)
  if styleId == 0 then return true end
  local chapter = itemCode and CHAPTER_OF[itemCode]
  local LCK = LibCharacterKnowledge
  if LCK and type(LCK.GetMotifKnowledgeForCharacter) == "function" and chapter then
    local knowledge = LCK.GetMotifKnowledgeForCharacter(styleId, chapter)
    if knowledge ~= nil and knowledge == LCK.KNOWLEDGE_KNOWN then return true end
    if knowledge ~= nil and knowledge == LCK.KNOWLEDGE_UNKNOWN then return false end
  end
  -- Nil when the game can't tell here: trusted only if it confirms the first style the character knows.
  local pattern = itemCode and PATTERN_OF[itemCode]
  local function Known(style)
    if pattern then return IsSmithingStyleKnown(style, pattern) end
    return IsSmithingStyleKnown(style)
  end
  local reference = GetFirstKnownItemStyleId()
  if not (reference and reference > 0 and Known(reference)) then return nil end
  return Known(styleId)
end

-- Materials
-- Writ field 2 (material code) -> the CP150 base material item.
local BASE_MATERIAL = {
  [188] = 64489, -- Rubedite Ingot
  [190] = 64506, -- Rubedo Leather
  [192] = 64502, -- Sanded Ruby Ash
  [194] = 64504, -- Ancestor Silk
  [255] = 135146, -- Platinum Ounce
}
function MasterWritsCompanion.Gear.IsMaterialCode(code)
  return BASE_MATERIAL[code] ~= nil
end

function MasterWritsCompanion.Gear.MaterialCodeOf(itemId)
  for code, id in pairs(BASE_MATERIAL) do
    if id == itemId then return code end
  end
end

local BASE_MATERIALS_BY_CRAFT = {
  blacksmithing = { 64489 },
  clothier = { 64504, 64506 },
  woodworking = { 64502 },
  jewelry = { 135146 },
}
-- Writ field 1 (item code) -> base material count for one CP150 item (a tenth of the CP160 count the stations show).
local BASE_QUANTITY = {
  [53] = 11, [56] = 11, [59] = 11, [68] = 14, [67] = 14, [69] = 14, [62] = 10, -- axe, mace, sword, battle axe, greatsword, maul, dagger
  [46] = 15, [50] = 13, [52] = 13, [44] = 13, [49] = 14, [47] = 13, [48] = 13, -- cuirass, sabatons, gauntlets, helm, greaves, pauldron, girdle
  [28] = 15, [75] = 15, [32] = 13, [34] = 13, [26] = 13, [31] = 14, [29] = 13, [30] = 13, -- robe, jerkin, shoes, gloves, hat, breeches, epaulets, sash
  [37] = 15, [41] = 13, [43] = 13, [35] = 13, [40] = 14, [38] = 13, [39] = 13, -- jack, boots, bracers, helmet, guards, arm cops, belt
  [70] = 12, [72] = 12, [73] = 12, [74] = 12, [71] = 12, [65] = 14, -- bow, inferno, ice, lightning, restoration staff, shield
  [24] = 10, [18] = 15, -- ring, necklace
}
-- Improvement materials per step (green..gold). Jewelry platings have old and current ids: owned first.
local IMPROVEMENT = {
  blacksmithing = { { 54170 }, { 54171 }, { 54172 }, { 54173 } }, -- honing stone, dwarven oil, grain solvent, tempering alloy
  clothier = { { 54174 }, { 54175 }, { 54176 }, { 54177 } }, -- hemming, embroidery, elegant lining, dreugh wax
  woodworking = { { 54178 }, { 54179 }, { 54180 }, { 54181 } }, -- pitch, turpen, mastic, rosin
  jewelry = { { 203631, 135147 }, { 203632, 135148 }, { 203633, 135149 }, { 203634, 135150 } }, -- terne, iridium, zircon, chromium
}
local CRAFT_TYPE = {
  blacksmithing = CRAFTING_TYPE_BLACKSMITHING, clothier = CRAFTING_TYPE_CLOTHIER,
  woodworking = CRAFTING_TYPE_WOODWORKING, jewelry = CRAFTING_TYPE_JEWELRYCRAFTING,
}
-- The improvement passive raises the chance per booster by this many percent (150 at full rank).
local BOOSTER_BONUS = {
  blacksmithing = NON_COMBAT_BONUS_BLACKSMITHING_BOOSTER_BONUS, clothier = NON_COMBAT_BONUS_CLOTHIER_BOOSTER_BONUS,
  woodworking = NON_COMBAT_BONUS_WOODWORKING_BOOSTER_BONUS, jewelry = NON_COMBAT_BONUS_JEWELRYCRAFTING_BOOSTER_BONUS,
}
-- Chance per booster without the passive: 5, 7, 10 and 20 boosters for a sure step; 2, 3, 4 and 8 at full rank.
local BASE_CHANCE = { 20, 100 / 7, 10, 5 }
local CRAFTED_QUALITY = 1

local function Owned(itemId)
  local backpack, bank, craftBag = GetItemLinkStacks(MasterWritsCompanion.LinkFromItemId(itemId))
  return backpack + bank + craftBag
end

function MasterWritsCompanion.Gear.ImprovementItemId(craft, step)
  local candidates = IMPROVEMENT[craft] and IMPROVEMENT[craft][step]
  if not candidates then return nil end
  if #candidates == 1 then return candidates[1] end
  for _, id in ipairs(candidates) do
    if Owned(id) > 0 then return id end
  end
  local link = CRAFT_TYPE[craft] and GetSmithingImprovementItemLink(CRAFT_TYPE[craft], step)
  local id = link and link ~= "" and GetItemLinkItemId(link)
  if id and id ~= 0 then return id end
  return candidates[1]
end

-- Boosters for a sure improvement step at the character's current passive rank.
function MasterWritsCompanion.Gear.BoostersForStep(craft, step)
  local bonus = BOOSTER_BONUS[craft] and GetNonCombatBonus(BOOSTER_BONUS[craft]) or 0
  return math.ceil(100 / (BASE_CHANCE[step] * (1 + bonus / 100)) - 0.0001)
end

-- What one item of a gear writ takes besides the trait stone and style material: { itemId, quantity, kind }.
function MasterWritsCompanion.Gear.Materials(writType, fields)
  local materials = {}
  local base, count = BASE_MATERIAL[fields[2]], BASE_QUANTITY[fields[1]]
  if base and count then
    table.insert(materials, { itemId = base, quantity = count, kind = "Base" })
  end
  for step = CRAFTED_QUALITY, (fields[3] or CRAFTED_QUALITY) - 1 do
    local id = MasterWritsCompanion.Gear.ImprovementItemId(writType, step)
    if id then
      table.insert(materials, { itemId = id, quantity = MasterWritsCompanion.Gear.BoostersForStep(writType, step), kind = "Upgrade" })
    end
  end
  return materials
end

-- Base and improvement materials of a craft, for the Keep materials window.
function MasterWritsCompanion.Gear.CatalogMaterials(craft)
  local materials = {}
  for _, id in ipairs(BASE_MATERIALS_BY_CRAFT[craft] or {}) do
    table.insert(materials, { itemId = id, kind = "Base" })
  end
  for step = 1, #(IMPROVEMENT[craft] or {}) do
    table.insert(materials, { itemId = MasterWritsCompanion.Gear.ImprovementItemId(craft, step), kind = "Upgrade" })
  end
  return materials
end
