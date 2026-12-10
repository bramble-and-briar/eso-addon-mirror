local KelaPadUI = KelaPadUI

-- Enchanting favorites: the enchanting creation screen's side of the shared favorites
-- (kpui_craft_favorite_list.lua). A mix is the three runes. The store keeps one shape
-- for both stations, so the potency rune takes the first position (the "solvent" field)
-- and the essence and aspect runes are the two reagents. Extraction has no favorites.
local Favorites = KelaPadUI.CraftFavorites
local STATION = "enchanting"
local RUNE_TYPES = { ENCHANTING_RUNE_POTENCY, ENCHANTING_RUNE_ESSENCE, ENCHANTING_RUNE_ASPECT }

-- The station's own check for a rune, without its mode. The station's CanItemBeAddedToCraft
-- needs creation mode, and the root list (where Products builds its list) is not in it;
-- creation mode applies this same rune rule (DoesRunePassRequirements, sharedenchanting.lua).
local function CanItemBeAdded(bagId, slotIndex)
    local usedInCraftingType, _, runeType, rankRequirement, rarityRequirement = GetItemCraftingInfo(bagId, slotIndex)
    return usedInCraftingType == CRAFTING_TYPE_ENCHANTING and DoesRunePassRequirements(runeType, rankRequirement, rarityRequirement)
end

-- The role of a bag item for the product search: 1 potency, 2 essence, 3 aspect (the
-- order of RUNE_TYPES), or nil for anything the station cannot take now.
local RUNE_ROLE = { [ENCHANTING_RUNE_POTENCY] = 1, [ENCHANTING_RUNE_ESSENCE] = 2, [ENCHANTING_RUNE_ASPECT] = 3 }
local function Classify(bagId, slotIndex)
    local usedInCraftingType, _, runeType = GetItemCraftingInfo(bagId, slotIndex)
    local role = RUNE_ROLE[runeType]
    if usedInCraftingType == CRAFTING_TYPE_ENCHANTING and role and CanItemBeAdded(bagId, slotIndex) then
        return role
    end
    return nil
end

-- The glyph link for a bag combination (potency, essence, aspect), or nil when the game
-- does not know the glyph yet.
local function GlyphLinkForCombo(combo, index)
    local potency, essence, aspect = index[combo.solvent], index[combo.reagents[1]], index[combo.reagents[2]]
    local link = GetEnchantingResultingItemLink(potency.bagId, potency.slotIndex, essence.bagId, essence.slotIndex, aspect.bagId, aspect.slotIndex)
    if link == "" then
        return nil
    end
    return link
end

-- The product search's key for a glyph: its item ID, or nil when the glyph is unknown.
local function ProbeEnchanting(combo, index)
    local link = GlyphLinkForCombo(combo, index)
    if link then
        return GetItemLinkItemId(link), link
    end
    return nil
end

-- The station makes one at a time while a rune is not known.
local function CountCap(product, index)
    local combo = product.combo
    -- The saved combination is sorted, so the essence rune is the reagent that is not the aspect.
    local essenceId = combo.reagents[1] == product.aspect and combo.reagents[2] or combo.reagents[1]
    local potency, essence, aspect = index[combo.solvent], index[essenceId], index[product.aspect]
    if potency and essence and aspect
        and not AreAllEnchantingRunesKnown(potency.bagId, potency.slotIndex, essence.bagId, essence.slotIndex, aspect.bagId, aspect.slotIndex) then
        return 1
    end
    return nil
end

-- The mix in the three rune slots, or nil when any rune slot is empty.
local function SlottedCombo()
    local itemIds = {}
    for position, runeType in ipairs(RUNE_TYPES) do
        local slot = GAMEPAD_ENCHANTING.runeSlots[runeType]
        if not slot:HasItem() then
            return nil
        end
        local bagId, slotIndex = slot:GetBagAndSlot()
        itemIds[position] = GetItemId(bagId, slotIndex)
    end
    return Favorites.MakeCombo(itemIds[1], { itemIds[2], itemIds[3] })
end

-- The link of the glyph the slotted runes make. The game gives an empty link while the
-- glyph is still unknown, and that is not saved as a name (CleanProductLink drops it).
local function ProductLink()
    return GetEnchantingResultingItemLink(GAMEPAD_ENCHANTING:GetAllCraftingBagAndSlots())
end

local function FillSlots(slots)
    local enchanting = GAMEPAD_ENCHANTING
    enchanting:ClearSelections()
    for _, place in ipairs(slots) do
        enchanting:AddItemToCraft(place.bagId, place.slotIndex)
    end
    enchanting:UpdateSelection()
    KEYBIND_STRIP:UpdateKeybindButtonGroup(enchanting.keybindEnchantingStripDescriptor)
    SCREEN_NARRATION_MANAGER:QueueParametricListEntry(enchanting.inventory.list)
end

function KelaPadUI.SetupEnchantingFavorites()
    KelaPadUI.CraftFavoriteList.Setup(
    {
        station = STATION,
        dialogName = "KELA_ENCHANTING_FAVORITES",
        retryEventName = "KelaPadUI_EnchantingFavorites",
        emptyText = KELA_ENCHANTING_FAVORITE_EMPTY,
        isReady = function()
            return GAMEPAD_ENCHANTING ~= nil and GAMEPAD_ENCHANTING.keybindEnchantingStripDescriptor ~= nil and GAMEPAD_ENCHANTING_CREATION_SCENE ~= nil
        end,
        -- The enchanting strip is shared with extraction, so the keys show in creation only.
        isCreationShowing = function()
            return GAMEPAD_ENCHANTING_CREATION_SCENE:IsShowing()
        end,
        strip = function()
            return GAMEPAD_ENCHANTING.keybindEnchantingStripDescriptor
        end,
        -- The Products screen (kpui_craft_products.lua): its filter menu, the station's
        -- interaction (its scene joins the station's own), and the root list it opens from.
        filterDialogName = "KELA_ENCHANTING_PRODUCT_FILTERS",
        interaction = function()
            return GAMEPAD_ENCHANTING.enchantingStationInteraction
        end,
        modeClass = ZO_GamepadEnchanting,
        modeList = function()
            return GAMEPAD_ENCHANTING.modeList
        end,
        creationScene = function()
            return GAMEPAD_ENCHANTING_CREATION_SCENE
        end,
        creationSceneName = "gamepad_enchanting_creation",
        -- Two reagent positions (essence and aspect); the potency rune is the first position.
        reagentSlotCount = function()
            return 2
        end,
        reagentLimit = function()
            return 2
        end,
        slottedCombo = SlottedCombo,
        productLink = ProductLink,
        canItemBeAdded = CanItemBeAdded,
        fillSlots = FillSlots,
        -- The product search: potency runes are role 1, essence role 2 and aspect role 3.
        shape = "enchanting",
        roleCount = 3,
        classify = Classify,
        probe = ProbeEnchanting,
        productLinkForCombo = GlyphLinkForCombo,
        countCap = CountCap,
    })
end
