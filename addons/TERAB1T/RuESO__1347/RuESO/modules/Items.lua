--[[
    Item tooltips: name, enchantment, trait, set.

    Tooltips (both native keyboard ones and Lua gamepad ones) format these
    fields through SI_* game strings. While a tooltip is being built, the
    strings are temporarily replaced with bilingual text and then restored.
]]

local RuESO = RuESO
local Util = RuESO.Util
local Hooks = RuESO.Hooks
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local Items = RuESO:NewModule("items", {
    options = { OPTION.ITEM_NAMES, OPTION.ITEM_ENCHANTS, OPTION.ITEM_TRAITS, OPTION.ITEM_SETS },
    requiresDatabase = true,
})

local Key = Util.Key
local Compose = Util.Compose

local OVERRIDDEN_STRINGS = {
    SI_TOOLTIP_ITEM_NAME,
    SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY,
    SI_ITEM_FORMAT_STR_ENCHANT_HEADER_NAMED,
    SI_ITEM_FORMAT_STR_ITEM_TRAIT_HEADER,
    SI_ITEM_FORMAT_STR_ITEM_TRAIT_WITH_ICON_HEADER,
    SI_ITEM_FORMAT_STR_SET_NAME,
    SI_ITEM_FORMAT_STR_PERFECTED_SET_NAME,
    SI_ITEM_FORMAT_STR_SET_NAME_NO_COUNT,
}

local data
local enchants = RuESO.Static.enchants
local originalStrings = {}

---------------------------------------------------------------------------
-- Item name
---------------------------------------------------------------------------

local function IsWordBoundary(text, index)
    return index < 1 or index > #text or text:sub(index, index) == " "
end

-- Glyph: "<potency prefix> <glyph name>".
local function GlyphName(nameKey, itemId)
    local english = data.Items[itemId]
    if not english then
        return nil
    end
    local bestKey, bestValue
    for prefixKey, prefixValue in pairs(data.EnchantPrefixes) do
        if Util.StartsWith(nameKey, prefixKey .. " ") and (not bestKey or #prefixKey > #bestKey) then
            bestKey, bestValue = prefixKey, prefixValue
        end
    end
    if bestValue then
        return bestValue .. " " .. english
    end
    return english
end

-- Equipment: "<material prefix> <base> <enchantment suffix>".
local function EquipmentName(nameKey, baseKey)
    local english = data.Parts[baseKey]
    local startIndex, endIndex = Util.Contains(nameKey, baseKey)
    if not startIndex or not IsWordBoundary(nameKey, startIndex - 1) or not IsWordBoundary(nameKey, endIndex + 1) then
        return english
    end

    local words = {}
    local prefix = nameKey:sub(1, startIndex - 2)
    if prefix ~= "" then
        local englishPrefix = data.Prefixes[Util.Stem(prefix)]
        if englishPrefix then
            words[#words + 1] = englishPrefix
        end
    end
    words[#words + 1] = english
    local affix = nameKey:sub(endIndex + 2)
    if affix ~= "" then
        local englishAffix = data.Affixes[affix]
        if englishAffix then
            words[#words + 1] = englishAffix
        end
    end
    return table.concat(words, " ")
end

-- Container: "<prefix> <name>".
local function ContainerName(nameKey, baseKey, itemId)
    local english = data.Items[itemId]
    if not english or nameKey == baseKey then
        return english
    end
    local prefix = nameKey:match("^(%S+) ")
    local englishPrefix = prefix and data.Prefixes[Util.Stem(prefix)]
    if englishPrefix then
        return englishPrefix .. " " .. english
    end
    return english
end

local function EnglishItemName(link, itemType, itemName)
    local itemId = GetItemLinkItemId(link)
    local nameKey = Key(itemName)
    if not nameKey then
        return nil
    end

    if itemType == ITEMTYPE_GLYPH_ARMOR or itemType == ITEMTYPE_GLYPH_JEWELRY or itemType == ITEMTYPE_GLYPH_WEAPON then
        return GlyphName(nameKey, itemId)
    elseif itemType == ITEMTYPE_POTION or itemType == ITEMTYPE_POISON then
        return data.Potions[nameKey] or data.Items[itemId]
    end

    local baseKey = Key(GetItemLinkName(Util.ItemLink(itemId)))
    if itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON then
        if baseKey and data.Parts[baseKey] then
            return EquipmentName(nameKey, baseKey)
        end
    elseif itemType == ITEMTYPE_CONTAINER then
        return ContainerName(nameKey, baseKey, itemId)
    end
    return data.Items[itemId]
end

---------------------------------------------------------------------------
-- Building tooltip overrides
---------------------------------------------------------------------------

local function IsEquipment(itemType)
    return itemType == ITEMTYPE_ARMOR or itemType == ITEMTYPE_WEAPON
end

local function IsGlyph(itemType)
    return itemType == ITEMTYPE_GLYPH_ARMOR or itemType == ITEMTYPE_GLYPH_JEWELRY or itemType == ITEMTYPE_GLYPH_WEAPON
end

local function IsTraitItem(itemType)
    return itemType == ITEMTYPE_ARMOR_TRAIT or itemType == ITEMTYPE_JEWELRY_TRAIT or itemType == ITEMTYPE_WEAPON_TRAIT
end

local function AddNameOverride(overrides, link, itemType, withQuantity)
    local mode = RuESO:GetOption(OPTION.ITEM_NAMES)
    if mode == MODE.RU then
        return
    end
    local itemName = GetItemLinkName(link)
    local english = EnglishItemName(link, itemType, itemName)
    if english then
        -- Format with the saved original: an outer hook (LayoutItemWithStackCount
        -- around LayoutItem) may already have overridden SI_TOOLTIP_ITEM_NAME.
        local russian = ZO_CachedStrFormat(originalStrings[SI_TOOLTIP_ITEM_NAME], itemName)
        local text = Compose(mode, russian, english)
        overrides[SI_TOOLTIP_ITEM_NAME] = Util.InjectArgument(originalStrings[SI_TOOLTIP_ITEM_NAME], 1, text)
        -- Gamepad titles with a stack count ("Name (5)") are built with this
        -- one; it is overridden only around LayoutItemWithStackCount.
        if withQuantity then
            overrides[SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY] = Util.InjectArgument(originalStrings[SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY], 1, text)
        end
    end
end

local function AddEnchantOverride(overrides, link, itemType)
    local mode = RuESO:GetOption(OPTION.ITEM_ENCHANTS)
    if mode == MODE.RU or not (IsEquipment(itemType) or IsGlyph(itemType)) then
        return
    end
    local english = enchants[GetItemLinkFinalEnchantId(link)]
    if not english then
        return
    end
    local _, enchantHeader = GetItemLinkEnchantInfo(link)
    local russian = enchantHeader and enchantHeader:match(": (.+)$")
    if russian then
        local text = Compose(mode, russian, english)
        overrides[SI_ITEM_FORMAT_STR_ENCHANT_HEADER_NAMED] = Util.InjectArgument(originalStrings[SI_ITEM_FORMAT_STR_ENCHANT_HEADER_NAMED], 1, text)
    end
end

local function AddTraitOverride(overrides, link, itemType)
    local mode = RuESO:GetOption(OPTION.ITEM_TRAITS)
    if mode == MODE.RU or not (IsEquipment(itemType) or IsTraitItem(itemType)) then
        return
    end
    local traitType = GetItemLinkTraitType(link)
    local english = data.Traits[traitType]
    if not english then
        return
    end
    local text = Compose(mode, GetString("SI_ITEMTRAITTYPE", traitType), english)
    overrides[SI_ITEM_FORMAT_STR_ITEM_TRAIT_HEADER] = Util.InjectArgument(originalStrings[SI_ITEM_FORMAT_STR_ITEM_TRAIT_HEADER], 1, text)
    overrides[SI_ITEM_FORMAT_STR_ITEM_TRAIT_WITH_ICON_HEADER] = Util.InjectArgument(originalStrings[SI_ITEM_FORMAT_STR_ITEM_TRAIT_WITH_ICON_HEADER], 2, text)
end

local function GetItemSet(link, itemType)
    if IsEquipment(itemType) then
        local hasSet, setName, _, _, _, setId = GetItemLinkSetInfo(link, false)
        if hasSet then
            return setId, setName
        end
    elseif itemType == ITEMTYPE_CONTAINER then
        for index = 1, GetItemLinkNumContainerSetIds(link) do
            local hasSet, setName, _, _, _, setId = GetItemLinkContainerSetInfo(link, index)
            if hasSet and data.Sets[setId] then
                return setId, setName
            end
        end
    end
    return nil
end

local QUOTED_ARGUMENT = "«<<1>>»"

-- Set header strings that take the set name as <<1>> (regular and perfected sets).
local SET_NAME_STRINGS = { SI_ITEM_FORMAT_STR_SET_NAME, SI_ITEM_FORMAT_STR_PERFECTED_SET_NAME }

local function SetNameFormat(formatString, mode, russian, english)
    if Util.Contains(formatString, QUOTED_ARGUMENT) then
        -- Set name in quotes: the English name goes outside the quotes.
        local text
        if mode == MODE.RUEN then
            text = string.format("«%s» (%s)", russian, english)
        elseif mode == MODE.ENRU then
            text = string.format("«%s» (%s)", english, russian)
        else
            text = Compose(mode, "«" .. russian .. "»", "«" .. english .. "»")
        end
        return Util.PlainReplace(formatString, QUOTED_ARGUMENT, text)
    end
    return Util.InjectArgument(formatString, 1, Compose(mode, russian, english))
end

local function AddSetOverride(overrides, link, itemType)
    local mode = RuESO:GetOption(OPTION.ITEM_SETS)
    if mode == MODE.RU then
        return
    end
    local setId, setName = GetItemSet(link, itemType)
    local english = setId and data.Sets[setId]
    if not english then
        return
    end
    local russian = ZO_CachedStrFormat("<<1>>", setName)
    for _, stringId in ipairs(SET_NAME_STRINGS) do
        overrides[stringId] = SetNameFormat(originalStrings[stringId], mode, russian, english)
    end
end

-- Only item links have item names. Store rows and SetLink also pass
-- collectible, antiquity and other links, whose ids mean something else.
local function IsItemLink(link)
    return type(link) == "string" and link ~= "" and GetLinkType(link) == LINK_TYPE_ITEM
end

local function BuildOverrides(link, withQuantity)
    if not IsItemLink(link) then
        return nil
    end
    local itemType = GetItemLinkItemType(link)
    local overrides = {}
    AddNameOverride(overrides, link, itemType, withQuantity)
    AddEnchantOverride(overrides, link, itemType)
    AddTraitOverride(overrides, link, itemType)
    AddSetOverride(overrides, link, itemType)
    if next(overrides) == nil then
        return nil
    end
    return overrides
end

Items.BuildOverrides = BuildOverrides

-- Item link -> English name (false when there is none). Lists call this on
-- every row setup (including scrolling), so results are cached. The database
-- only changes with a UI reload, so entries never go stale; the cache is
-- simply dropped when it grows too large.
local ENGLISH_NAME_CACHE_LIMIT = 5000
local englishNameCache = {}
local englishNameCacheSize = 0

-- English name of the item behind a link, or nil. Works regardless of whether
-- the tooltip hooks of this module are installed.
function Items.GetEnglishName(link)
    if not IsItemLink(link) then
        return nil
    end
    local cached = englishNameCache[link]
    if cached ~= nil then
        return cached or nil
    end
    if not RuESO.Database:IsReady() then
        return nil
    end
    data = RuESO.Database:GetData()
    local english = EnglishItemName(link, GetItemLinkItemType(link), GetItemLinkName(link))

    if englishNameCacheSize >= ENGLISH_NAME_CACHE_LIMIT then
        englishNameCache = {}
        englishNameCacheSize = 0
    end
    englishNameCache[link] = english or false
    englishNameCacheSize = englishNameCacheSize + 1
    return english
end

---------------------------------------------------------------------------
-- Hooks
---------------------------------------------------------------------------

local function Identity(value)
    return value
end

-- Tooltip method; the item link is computed from its arguments.
local function HookTooltip(tooltip, methodName, getLink)
    Hooks.Wrap(tooltip, methodName, function(original, self, ...)
        return Hooks.WithStrings(BuildOverrides((getLink(...))), original, self, ...)
    end)
end

-- Object method; the link is computed from self and the arguments.
local function HookMethod(target, methodName, getLink)
    Hooks.Wrap(target, methodName, function(original, self, ...)
        return Hooks.WithStrings(BuildOverrides((getLink(self, ...))), original, self, ...)
    end)
end

-- SetBagItem(bagId, slotIndex, displayFlags): the third argument is not a
-- link style, so only the bag and slot are passed on.
local function GetBagItemLink(bagId, slotIndex)
    return GetItemLink(bagId, slotIndex)
end

local function GetWornItemLink(equipSlot, bagId)
    return GetItemLink(bagId or BAG_WORN, equipSlot)
end

local function GetKnownAlchemyResultLink(...)
    local link, result = GetAlchemyResultingItemLink(...)
    if result ~= PROSPECTIVE_ALCHEMY_RESULT_KNOWN then
        return ""
    end
    return link
end

local function InstallKeyboardHooks()
    HookTooltip(ItemTooltip, "SetAttachedMailItem", GetAttachedItemLink)
    HookTooltip(ItemTooltip, "SetBagItem", GetBagItemLink)
    HookTooltip(ItemTooltip, "SetBuybackItem", GetBuybackItemLink)
    HookTooltip(ItemTooltip, "SetLink", Identity)
    HookTooltip(ItemTooltip, "SetLootItem", GetLootItemLink)
    HookTooltip(ItemTooltip, "SetStoreItem", GetStoreItemLink)
    HookTooltip(ItemTooltip, "SetTradeItem", GetTradeItemLink)
    HookTooltip(ItemTooltip, "SetTradingHouseItem", GetTradingHouseSearchResultItemLink)
    HookTooltip(ItemTooltip, "SetTradingHouseListing", GetTradingHouseListingItemLink)
    HookTooltip(ItemTooltip, "SetWornItem", GetWornItemLink)
    HookTooltip(ItemTooltip, "SetReward", GetItemRewardItemLink)
    HookTooltip(ItemTooltip, "SetItemUsingEnchantment", GetEnchantedItemResultingItemLink)
    HookTooltip(ItemTooltip, "SetAction", GetSlotItemLink)
    HookTooltip(ItemTooltip, "SetItemSetCollectionPieceLink", Identity)
    HookTooltip(PopupTooltip, "SetLink", Identity)

    -- Set tooltip in the collections (header without the item counter).
    Hooks.Wrap(ItemTooltip, "SetGenericItemSet", function(original, self, itemSetId, ...)
        local overrides
        local mode = RuESO:GetOption(OPTION.ITEM_SETS)
        local english = itemSetId and data.Sets[itemSetId]
        if mode ~= MODE.RU and english then
            local text = Compose(mode, ZO_CachedStrFormat("<<1>>", GetItemSetName(itemSetId)), english)
            overrides = { [SI_ITEM_FORMAT_STR_SET_NAME_NO_COUNT] = Util.InjectArgument(originalStrings[SI_ITEM_FORMAT_STR_SET_NAME_NO_COUNT], 1, text) }
        end
        return Hooks.WithStrings(overrides, original, self, itemSetId, ...)
    end)

    HookTooltip(GetControl("ZO_AlchemyTopLevelTooltip"), "SetPendingAlchemyItem", GetKnownAlchemyResultLink)
    HookTooltip(GetControl("ZO_EnchantingTopLevelTooltip"), "SetPendingEnchantingItem", GetEnchantingResultingItemLink)
    HookTooltip(GetControl("ZO_ProvisionerTopLevelTooltip"), "SetProvisionerResultItem", GetRecipeResultItemLink)
    HookTooltip(GetControl("ZO_SmithingTopLevelCreationPanelResultTooltip"), "SetPendingSmithingItem", GetSmithingPatternResultLink)
    HookTooltip(GetControl("ZO_SmithingTopLevelImprovementPanelResultTooltip"), "SetSmithingImprovementResult", GetSmithingImprovedItemLink)
    local retraitTooltip = GetControl("ZO_RetraitStation_KeyboardTopLevelRetraitPanelResultTooltip")
    HookTooltip(retraitTooltip, "SetPendingRetraitItem", GetResultingItemLinkAfterRetrait)
    HookTooltip(retraitTooltip, "SetBagItem", GetBagItemLink)
    HookTooltip(GetControl("ZO_RetraitStation_KeyboardTopLevelReconstructPanelOptionsPreviewTooltip"), "SetItemSetCollectionPieceLink", Identity)
end

-- Comparative tooltips are built natively without an accessible Lua method:
-- the override is applied on the equipped-info game data and removed right
-- after ShowComparativeTooltips returns, or on the next frame at the latest.
-- The window must stay short: any other formatting of these strings while
-- they are overridden gets the comparative item's name.
local comparativeApplied = false

local function RestoreComparative()
    if comparativeApplied then
        comparativeApplied = false
        Hooks.ApplyStrings(originalStrings)
    end
end

local function OnComparativeGameData(_, gameDataType, ...)
    if gameDataType == TOOLTIP_GAME_DATA_EQUIPPED_INFO then
        local equipSlot, actorCategory = ...
        local bagId = GetWornBagForGameplayActorCategory(actorCategory or GAMEPLAY_ACTOR_CATEGORY_PLAYER)
        local overrides = BuildOverrides(GetItemLink(bagId, equipSlot))
        RestoreComparative()
        if overrides then
            Hooks.ApplyStrings(overrides)
            comparativeApplied = true
            zo_callLater(RestoreComparative, 0)
        end
    end
end

local function InstallComparativeHooks()
    for _, tooltip in ipairs({ ComparativeTooltip1, ComparativeTooltip2 }) do
        ZO_PreHookHandler(tooltip, "OnAddGameData", OnComparativeGameData)
    end
    Hooks.Wrap(ItemTooltip, "ShowComparativeTooltips", function(original, ...)
        original(...)
        RestoreComparative()
    end)
end

-- LayoutItem(itemLink, equipped, creatorName, forceFullDurability,
-- previewValueToAdd, itemName, ...): the title is SI_TOOLTIP_ITEM_NAME applied
-- to itemName. A caller-built name (with a stack count) already contains the
-- translation, so the title string must pass it through unchanged.
local LAYOUT_ITEM_NAME_ARG = 6

local function HookGamepadLayoutItem(tooltip)
    Hooks.Wrap(tooltip, "LayoutItem", function(original, self, link, ...)
        local overrides = BuildOverrides(link)
        if overrides and overrides[SI_TOOLTIP_ITEM_NAME] then
            local itemName = select(LAYOUT_ITEM_NAME_ARG - 1, ...)
            if type(itemName) == "string" and itemName ~= GetItemLinkName(link) then
                overrides[SI_TOOLTIP_ITEM_NAME] = originalStrings[SI_TOOLTIP_ITEM_NAME]
            end
        end
        return Hooks.WithStrings(overrides, original, self, link, ...)
    end)
end

local function GetExtractionLink(slot)
    if slot and slot:HasOneItem() then
        return GetItemLink(slot:GetItemBagAndSlot(1))
    end
    return ""
end

local function InstallGamepadHooks()
    for _, tooltipType in ipairs({ GAMEPAD_LEFT_TOOLTIP, GAMEPAD_RIGHT_TOOLTIP, GAMEPAD_MOVABLE_TOOLTIP, GAMEPAD_LEFT_DIALOG_TOOLTIP }) do
        local tooltip = GAMEPAD_TOOLTIPS:GetTooltip(tooltipType)
        HookGamepadLayoutItem(tooltip)
        -- Builds "Name (count)" with SI_TOOLTIP_ITEM_NAME_WITH_QUANTITY
        -- before calling LayoutItem.
        Hooks.Wrap(tooltip, "LayoutItemWithStackCount", function(original, self, link, ...)
            return Hooks.WithStrings(BuildOverrides(link, true), original, self, link, ...)
        end)
    end

    HookMethod(ZO_GamepadSmithingCreation, "SetupResultTooltip", function(_, ...)
        return GetSmithingPatternResultLink(...)
    end)
    HookMethod(ZO_GamepadSmithingImprovement, "SetupResultTooltip", function(_, ...)
        return GetSmithingImprovedItemLink(...)
    end)
    HookMethod(ZO_GamepadAlchemy, "UpdateTooltip", function(self)
        return GetKnownAlchemyResultLink(self:GetAllCraftingBagAndSlots())
    end)
    HookMethod(ZO_GamepadEnchanting, "UpdateTooltip", function(self)
        if self:IsCraftable() then
            return GetEnchantingResultingItemLink(self:GetAllCraftingBagAndSlots())
        elseif self:IsExtractable() then
            return GetExtractionLink(self.extractionSlot)
        end
        return ""
    end)
    HookMethod(ZO_GamepadSmithingExtraction, "RefreshTooltip", function(self)
        return GetExtractionLink(self.extractionSlot)
    end)
    HookMethod(ZO_RetraitStation_Retrait_Gamepad, "LayoutSourceItemTooltip", function(_, itemData)
        return itemData and GetItemLink(itemData.bagId, itemData.slotIndex) or ""
    end)
    HookMethod(ZO_RetraitStation_Retrait_Gamepad, "LayoutResultItemTooltip", function(self, traitData)
        local itemData = self.inventory and self.inventory:CurrentSelection()
        if itemData and traitData then
            return GetResultingItemLinkAfterRetrait(itemData.bagId, itemData.slotIndex, traitData.trait)
        end
        return ""
    end)
    HookMethod(ZO_RetraitStation_Reconstruct_Gamepad, "RefreshResultTooltip", function(self)
        if self.itemSetPieceData and self:IsOptionsModeShowing() then
            return self.itemSetPieceData:GetItemLink()
        end
        return ""
    end)

    -- Provisioning result tooltip: the tooltip itself is hooked rather than the
    -- whole method, otherwise the override would also affect the ingredient list.
    HookTooltip(GAMEPAD_PROVISIONER.resultTooltip.tip, "SetProvisionerResultItem", GetRecipeResultItemLink)

    -- Source item for improvement: LayoutImproveSourceSmithingItem(bagId,
    -- slotIndex, narrateAsCurrent). The third argument is a boolean, not a link
    -- style, so only the bag and slot are passed on.
    HookTooltip(SMITHING_GAMEPAD.improvementPanel.sourceTooltip.tip, "LayoutImproveSourceSmithingItem", GetBagItemLink)
end

local function InstallThirdPartyHooks()
    -- Tamriel Trade Centre formats the item name with the same string right inside
    -- tooltip construction, so it needs the original string. The method is
    -- checked too: another add-on may rename it in an update.
    local function KeepOriginalItemName(target)
        if target and type(target.New) == "function" then
            Hooks.Wrap(target, "New", function(original, ...)
                return Hooks.WithStrings({ [SI_TOOLTIP_ITEM_NAME] = originalStrings[SI_TOOLTIP_ITEM_NAME] }, original, ...)
            end)
        end
    end
    KeepOriginalItemName(TamrielTradeCentre_ItemInfo)
    KeepOriginalItemName(TamrielTradeCentre_MasterWritInfo)

    -- LibExtendedJournal item tooltip (Item Set Browser and other journal
    -- add-ons) and the WishList tooltip.
    if ExtendedJournalItemTooltip then
        HookTooltip(ExtendedJournalItemTooltip, "SetLink", Identity)
    end
    if WishListTooltip then
        HookTooltip(WishListTooltip, "SetLink", Identity)
    end
end

function Items:Install()
    data = RuESO.Database:GetData()
    for _, stringId in ipairs(OVERRIDDEN_STRINGS) do
        originalStrings[stringId] = GetString(stringId)
    end

    InstallKeyboardHooks()
    InstallComparativeHooks()
    InstallGamepadHooks()
    InstallThirdPartyHooks()
end

function Items:Refresh()
    data = RuESO.Database:GetData()
end
