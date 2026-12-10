local KelaPadUI = KelaPadUI

-- Alchemy favorites: the alchemy creation screen's side of the shared favorites
-- (kpui_craft_favorite_list.lua). A mix is a solvent and two or three reagents.
local Favorites = KelaPadUI.CraftFavorites
local STATION = "alchemy"

local function CanItemBeAdded(bagId, slotIndex)
    return GAMEPAD_ALCHEMY:CanItemBeAddedToCraft(bagId, slotIndex)
end

-- The reagent positions the station has now: the third one unlocks with rank.
local function ReagentLimit()
    return ZO_Alchemy_IsThirdAlchemySlotUnlocked() and 3 or 2
end

-- The role of a bag item for the product search: 1 for a solvent, 2 for a reagent, or
-- nil for anything the station cannot take now (a solvent above the player's rank).
local function Classify(bagId, slotIndex)
    local usedInCraftingType, craftingSubItemType = GetItemCraftingInfo(bagId, slotIndex)
    if usedInCraftingType ~= CRAFTING_TYPE_ALCHEMY then
        return nil
    end
    local role
    if craftingSubItemType == ITEMTYPE_REAGENT then
        role = 2
    elseif IsAlchemySolvent(craftingSubItemType) then
        role = 1
    else
        return nil
    end
    if CanItemBeAdded(bagId, slotIndex) then
        return role
    end
    return nil
end

-- The result call takes the solvent and the reagents in slot order; a two-reagent mix
-- gives no third reagent. Returns the item ID when the game knows the product.
local function ProbeAlchemy(combo, index)
    local solvent, reagent1, reagent2 = index[combo.solvent], index[combo.reagents[1]], index[combo.reagents[2]]
    local reagent3 = combo.reagents[3] and index[combo.reagents[3]]
    if reagent3 then
        return GetAlchemyResultingItemIdIfKnown(solvent.bagId, solvent.slotIndex, reagent1.bagId, reagent1.slotIndex,
            reagent2.bagId, reagent2.slotIndex, reagent3.bagId, reagent3.slotIndex)
    end
    return GetAlchemyResultingItemIdIfKnown(solvent.bagId, solvent.slotIndex, reagent1.bagId, reagent1.slotIndex,
        reagent2.bagId, reagent2.slotIndex)
end

-- The mix in the creation slots, or nil when the solvent or at least two distinct
-- reagents are not slotted.
local function SlottedCombo()
    local alchemy = GAMEPAD_ALCHEMY
    if not alchemy.solventSlot:HasItem() then
        return nil
    end
    local solventBagId, solventSlotIndex = alchemy.solventSlot:GetBagAndSlot()
    local reagentIds = {}
    for _, slot in ipairs(alchemy.reagentSlots) do
        if slot:HasItem() then
            local bagId, slotIndex = slot:GetBagAndSlot()
            reagentIds[#reagentIds + 1] = GetItemId(bagId, slotIndex)
        end
    end
    return Favorites.MakeCombo(GetItemId(solventBagId, solventSlotIndex), reagentIds)
end

-- The link of the item the slotted ingredients make, or nil when the game does not
-- know the result yet (a favorite is then named by its ingredients).
local function ProductLink()
    local alchemy = GAMEPAD_ALCHEMY
    local solventBagId, solventSlotIndex, reagent1BagId, reagent1SlotIndex, reagent2BagId, reagent2SlotIndex, reagent3BagId, reagent3SlotIndex = alchemy:GetAllCraftingBagAndSlots()
    local link, result = GetAlchemyResultingItemLink(solventBagId, solventSlotIndex, reagent1BagId, reagent1SlotIndex, reagent2BagId, reagent2SlotIndex, reagent3BagId, reagent3SlotIndex)
    if result == PROSPECTIVE_ALCHEMY_RESULT_KNOWN and link ~= "" then
        return link
    end
    return nil
end

-- The link of the product a bag combination makes, for a product row (the same call
-- as ProbeAlchemy, which has already said the product is known).
local function ProductLinkForCombo(combo, index)
    local solvent, reagent1, reagent2 = index[combo.solvent], index[combo.reagents[1]], index[combo.reagents[2]]
    local reagent3 = combo.reagents[3] and index[combo.reagents[3]]
    local link, result
    if reagent3 then
        link, result = GetAlchemyResultingItemLink(solvent.bagId, solvent.slotIndex, reagent1.bagId, reagent1.slotIndex,
            reagent2.bagId, reagent2.slotIndex, reagent3.bagId, reagent3.slotIndex)
    else
        link, result = GetAlchemyResultingItemLink(solvent.bagId, solvent.slotIndex, reagent1.bagId, reagent1.slotIndex,
            reagent2.bagId, reagent2.slotIndex)
    end
    if result == PROSPECTIVE_ALCHEMY_RESULT_KNOWN and link ~= "" then
        return link
    end
    return nil
end

-- Effect traits that make a potion or poison bad, named by their icon files (the icon
-- path is the same in every language; the trait name is not). Which traits are bad follows
-- the grouping in PotionMaker (Facit, Khrill and votan).
local NEGATIVE_TRAIT_ICON_PARTS = { "ravage", "lower", "stun", "reducespeed", "decreasehealing", "trait_dot", "trait_damage", "timidity" }

local function IsNegativeTrait(icon)
    local file = type(icon) == "string" and zo_strlower(icon) or ""
    for _, part in ipairs(NEGATIVE_TRAIT_ICON_PARTS) do
        if zo_plainstrfind(file, part) then
            return true
        end
    end
    return false
end

local function AddTraitCounts(counts, cancelling, icons, ...)
    for traitIndex = 1, NUM_ALCHEMY_TRAITS_PER_REAGENT do
        local name, icon, _, cancellingName = ZO_Alchemy_GetTraitInfo(traitIndex, ...)
        if name then
            counts[name] = (counts[name] or 0) + 1
            icons[name] = icon
        end
        if cancellingName then
            cancelling[cancellingName] = (cancelling[cancellingName] or 0) + 1
        end
    end
end

-- The effects a mix has, as the station works them out (alchemy_gamepad: a trait on two or
-- more reagents that no other reagent cancels), as sorted keys: "+" and the trait name for
-- a good effect, "-" and the name for a bad one.
local function EffectsForCombo(combo, index)
    local counts, cancelling, icons = {}, {}, {}
    for _, reagentId in ipairs(combo.reagents) do
        local place = index[reagentId]
        if place then
            AddTraitCounts(counts, cancelling, icons, GetAlchemyItemTraits(place.bagId, place.slotIndex))
        end
    end
    local effects = {}
    for name, count in pairs(counts) do
        if count > 1 and (cancelling[name] or 0) == 0 then
            effects[#effects + 1] = (IsNegativeTrait(icons[name]) and "-" or "+") .. name
        end
    end
    table.sort(effects)
    return effects
end

-- The station makes one at a time while a reagent has no known trait.
local function CountCap(product, index)
    for _, reagentId in ipairs(product.combo.reagents) do
        local place = index[reagentId]
        if place then
            local known = false
            for traitIndex = 1, NUM_ALCHEMY_TRAITS_PER_REAGENT do
                if IsAlchemyItemTraitKnown(place.bagId, place.slotIndex, traitIndex) then
                    known = true
                    break
                end
            end
            if not known then
                return 1
            end
        end
    end
    return nil
end

local function FillSlots(slots)
    local alchemy = GAMEPAD_ALCHEMY
    alchemy:ClearSelections(true)
    for _, place in ipairs(slots) do
        alchemy:AddItemToCraft(place.bagId, place.slotIndex)
    end
    alchemy:OnWorkbenchUpdated()
    SCREEN_NARRATION_MANAGER:QueueParametricListEntry(alchemy.inventory.list)
end

function KelaPadUI.SetupAlchemyFavorites()
    KelaPadUI.CraftFavoriteList.Setup(
    {
        station = STATION,
        dialogName = "KELA_ALCHEMY_FAVORITES",
        retryEventName = "KelaPadUI_AlchemyFavorites",
        emptyText = KELA_CRAFT_FAVORITE_EMPTY,
        isReady = function()
            return GAMEPAD_ALCHEMY ~= nil and GAMEPAD_ALCHEMY.mainKeybindStripDescriptor ~= nil and GAMEPAD_ALCHEMY_CREATION_SCENE ~= nil
        end,
        isCreationShowing = function()
            return GAMEPAD_ALCHEMY_CREATION_SCENE:IsShowing()
        end,
        strip = function()
            return GAMEPAD_ALCHEMY.mainKeybindStripDescriptor
        end,
        -- The Products screen (kpui_craft_products.lua): its filter menu, the station's
        -- interaction (its scene joins the station's own), and the root list it opens from.
        filterDialogName = "KELA_ALCHEMY_PRODUCT_FILTERS",
        interaction = function()
            return GAMEPAD_ALCHEMY.alchemyStationInteraction
        end,
        modeClass = ZO_GamepadAlchemy,
        modeList = function()
            return GAMEPAD_ALCHEMY.modeList
        end,
        creationScene = function()
            return GAMEPAD_ALCHEMY_CREATION_SCENE
        end,
        creationSceneName = "gamepad_alchemy_creation",
        -- The third reagent slot unlocks with rank (the game fills two while it is locked),
        -- so the limit is read when it is needed.
        reagentSlotCount = ReagentLimit,
        reagentLimit = ReagentLimit,
        slottedCombo = SlottedCombo,
        productLink = ProductLink,
        canItemBeAdded = CanItemBeAdded,
        fillSlots = FillSlots,
        -- The product search: solvents are role 1 and reagents role 2 (see Classify).
        shape = "alchemy",
        roleCount = 2,
        classify = Classify,
        probe = ProbeAlchemy,
        productLinkForCombo = ProductLinkForCombo,
        effectsForCombo = EffectsForCombo,
        countCap = CountCap,
    })
end
