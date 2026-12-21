-- =============================================================================
-- Ability Icons Framework (AIF) - Resource-Specific Power & Critical Potion Icons
-- =============================================================================
-- ESO Update 51 unified Spell/Weapon Power and Spell/Weapon Critical potions
-- into shared yellow bottle icons across two distinct bottle styles:
--   - Classic yellow (005, e.g. Essence of Power 30145 / 44714):
--       Restore Magicka only -> Classic Blue  (002)
--       Restore Stamina only -> Classic Green (003)
--       Both or neither      -> Keep Classic Yellow (005)
--   - Ornate yellow (012, e.g. Essence of Critical 30141 / 30146):
--       Restore Magicka only -> Ornate Blue   (009)
--       Restore Stamina only -> Ornate Green  (010)
--       Both or neither      -> Keep Ornate Yellow  (012)
--
-- All other potion families (Speed, Immovability, Heroism, Detection, Health,
-- etc.) are left untouched. Matching uses ITEMTYPE_POTION + the original
-- base-game icon family/tier (not hardcoded itemIds), so every variant and
-- level tier keeps its exact style automatically while safely ignoring poisons
-- and writs.
--
-- Returning canonical /esoui/art/icons/... paths allows ESO's RedirectTexture
-- engine to automatically apply AIF's active resolution (64/128/256) and any
-- third-party icon packs. Respects the `replaceMismatchedBaseIcons` setting.
-- =============================================================================

--- @class (partial) AbilityIconsFramework
AbilityIconsFramework                     = AbilityIconsFramework or {}
local AbilityIconsFramework               = AbilityIconsFramework

local math_floor                          = math.floor
local pairs                               = pairs
local select                              = select
local tonumber                            = tonumber
local zo_strsplit                         = zo_strsplit
local ZO_ClearTable                       = ZO_ClearTable
local ZO_PostHook                         = ZO_PostHook
local GetAlchemyResultingItemLink         = GetAlchemyResultingItemLink
local GetAttachedItemLink                 = GetAttachedItemLink
local GetBuybackItemLink                  = GetBuybackItemLink
local GetGuildSpecificItemLink            = GetGuildSpecificItemLink
local GetItemLink                         = GetItemLink
local GetItemType                         = GetItemType
local GetItemLinkItemType                 = GetItemLinkItemType
local GetLastCraftingResultItemLink       = GetLastCraftingResultItemLink
local GetLootItemLink                     = GetLootItemLink
local GetSlotItemLink                     = GetSlotItemLink
local GetStoreItemLink                    = GetStoreItemLink
local GetTradeItemLink                    = GetTradeItemLink
local GetTradingHouseListingItemLink      = GetTradingHouseListingItemLink
local GetTradingHouseSearchResultItemLink = GetTradingHouseSearchResultItemLink

--------------------------------------------------------------------------------
-- Constants & Cache
--------------------------------------------------------------------------------

local EFFECT_RESTORE_MAGICKA              = 3
local EFFECT_RESTORE_STAMINA              = 5

local POTION_ICON_LOOKUP                  = {}
do
    local families = {
        { source = "005", magicka = "002", stamina = "003" },
        { source = "012", magicka = "009", stamina = "010" },
    }
    local tiers = { "001", "002", "003", "004", "005" }
    for _, fam in pairs(families) do
        for _, tier in pairs(tiers) do
            local key = AbilityIconsFramework.esoIcon("consumable_potion_" .. fam.source .. "_type_" .. tier .. ".dds")
            POTION_ICON_LOOKUP[key] = {
                magicka = AbilityIconsFramework.esoIcon("consumable_potion_" .. fam.magicka .. "_type_" .. tier .. ".dds"),
                stamina = AbilityIconsFramework.esoIcon("consumable_potion_" .. fam.stamina .. "_type_" .. tier .. ".dds"),
            }
        end
    end
end

-- Captured original engine APIs (populated in InitializePowerPotions)
local ZO_GetItemInfo
local ZO_GetItemLinkInfo

-- Fast bounded lookup cache: potion itemLink -> canonical icon path string
-- Only matching potion overrides are cached; non-potions are never stored (A13).
local MAX_LINK_CACHE_SIZE = 512
local linkIconCache = {}
local linkIconCacheCount = 0

local function CachePotionIcon(itemLink, iconPath)
    if linkIconCache[itemLink] == nil then
        if linkIconCacheCount >= MAX_LINK_CACHE_SIZE then
            ZO_ClearTable(linkIconCache)
            linkIconCacheCount = 0
        end
        linkIconCacheCount = linkIconCacheCount + 1
    end
    linkIconCache[itemLink] = iconPath
end

--------------------------------------------------------------------------------
-- Helpers & Potion Effect Inspection
--------------------------------------------------------------------------------

local function IsEnabled()
    local settings = AbilityIconsFramework.GetSettings()
    return settings ~= nil and settings.replaceMismatchedBaseIcons == true
end

--- Extracts the 21st colon-delimited field (alchemy potionData) from an ESO itemLink.
--- @param itemLink string
--- @return number potionData
local function GetPotionDataFromItemLink(itemLink)
    local data = itemLink:match("|H.:item:(.-)|h")
    if not data then return 0 end
    local result = select(21, zo_strsplit(":", data))
    return tonumber(result) or 0
end

--- Resolves the resource-specific icon path for a Power (005) or Critical (012)
--- potion itemLink. Returns nil when disabled, non-matching, or restoring both/neither.
--- @param itemLink string?
--- @param origIcon string? Optional pre-fetched unmodified base-game icon path.
--- @return string? iconPath
function AbilityIconsFramework.GetPowerPotionIcon(itemLink, origIcon)
    if not IsEnabled() then return nil end
    if not itemLink or itemLink == "" then return nil end

    local cached = linkIconCache[itemLink]
    if cached ~= nil then
        return cached or nil
    end

    if GetItemLinkItemType(itemLink) ~= ITEMTYPE_POTION then
        return nil
    end

    if not origIcon then
        local getLinkInfo = ZO_GetItemLinkInfo or GetItemLinkInfo
        origIcon = getLinkInfo(itemLink)
    end

    local targets = origIcon and POTION_ICON_LOOKUP[origIcon]
    if not targets then
        return nil
    end

    local potionData = GetPotionDataFromItemLink(itemLink)
    if potionData == 0 then
        return nil
    end

    -- Mask each byte with % 128 to strip ESO's 0x80 high-bit effect flag
    local e1 = potionData % 128
    local e2 = math_floor(potionData / 256) % 128
    local e3 = math_floor(potionData / 65536) % 128

    local hasMagicka = (e1 == EFFECT_RESTORE_MAGICKA or e2 == EFFECT_RESTORE_MAGICKA or e3 == EFFECT_RESTORE_MAGICKA)
    local hasStamina = (e1 == EFFECT_RESTORE_STAMINA or e2 == EFFECT_RESTORE_STAMINA or e3 == EFFECT_RESTORE_STAMINA)

    local iconPath
    if hasMagicka and not hasStamina then
        iconPath = targets.magicka
    elseif hasStamina and not hasMagicka then
        iconPath = targets.stamina
    else
        CachePotionIcon(itemLink, false)
        return nil
    end

    CachePotionIcon(itemLink, iconPath)
    return iconPath
end

--------------------------------------------------------------------------------
-- Tooltip & Inventory Hooks
--------------------------------------------------------------------------------

local function GetBagItemLinkDefault(bagId, slotIndex)
    return GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT)
end

local function GetTradeItemLinkDefault(who, tradeIndex)
    return GetTradeItemLink(who, tradeIndex, LINK_STYLE_DEFAULT)
end

local function GetAttachedItemLinkDefault(mailId, attachIndex)
    return GetAttachedItemLink(mailId, attachIndex, LINK_STYLE_DEFAULT)
end

local tooltipFunctions = {
    ["SetBagItem"]                = GetBagItemLinkDefault,
    ["SetTradeItem"]              = GetTradeItemLinkDefault,
    ["SetBuybackItem"]            = GetBuybackItemLink,
    ["SetStoreItem"]              = GetStoreItemLink,
    ["SetAttachedMailItem"]       = GetAttachedItemLinkDefault,
    ["SetLootItem"]               = GetLootItemLink,
    ["SetTradingHouseItem"]       = GetTradingHouseSearchResultItemLink,
    ["SetTradingHouseListing"]    = GetTradingHouseListingItemLink,
    ["SetGuildSpecificItem"]      = GetGuildSpecificItemLink,
    ["SetPendingAlchemyItem"]     = GetAlchemyResultingItemLink,
    ["SetLastCraftingResultItem"] = GetLastCraftingResultItemLink,
}

local function ReturnItemLink(itemLink)
    return itemLink
end

local function HookTooltipMethod(tooltipControl, method, linkFunc)
    if not (tooltipControl and tooltipControl[method]) then return end
    ZO_PostHook(tooltipControl, method, function(self, ...)
        if not IsEnabled() then return end
        local link = linkFunc(...)
        local icon = AbilityIconsFramework.GetPowerPotionIcon(link)
        if icon then
            ZO_ItemIconTooltip_OnAddGameData(self, TOOLTIP_GAME_DATA_ITEM_ICON, icon)
        end
    end)
end

local function InitializeTooltipHooks()
    for method, linkFunc in pairs(tooltipFunctions) do
        HookTooltipMethod(ItemTooltip, method, linkFunc)
    end
    HookTooltipMethod(ItemTooltip, "SetLink", ReturnItemLink)
    HookTooltipMethod(PopupTooltip, "SetLink", ReturnItemLink)

    -- Gamepad alchemy workbench uses LayoutAlchemyPreview on ZO_CraftingTooltip_Gamepad (A08).
    -- GAMEPAD_ALCHEMY.tooltip.tip is a UI userdata control (not a Lua table), so use ZO_PostHook.
    if GAMEPAD_ALCHEMY and GAMEPAD_ALCHEMY.tooltip and GAMEPAD_ALCHEMY.tooltip.tip then
        ZO_PostHook(GAMEPAD_ALCHEMY.tooltip.tip, "LayoutAlchemyPreview",
            function(tooltip, itemLink, _, prospectiveAlchemyResult)
                if not IsEnabled() then return end
                if prospectiveAlchemyResult ~= PROSPECTIVE_ALCHEMY_RESULT_KNOWN or not itemLink or itemLink == "" then return end
                if not tooltip.icon then return end
                local icon = AbilityIconsFramework.GetPowerPotionIcon(itemLink)
                if icon then
                    tooltip.icon:SetTexture(icon)
                end
            end)
    end
end

local SLOT_UPDATE_THRESHOLD = 10

function AbilityIconsFramework.RefreshInventoryPowerPotions()
    if not (ZO_GetItemInfo and SHARED_INVENTORY and SHARED_INVENTORY.bagCache) then return end

    local enabled = IsEnabled()
    for bagId, bagSlots in pairs(SHARED_INVENTORY.bagCache) do
        local dirtySlots = nil
        local dirtyCount = 0
        for slotIndex, slotData in pairs(bagSlots) do
            if slotData and GetItemType(bagId, slotIndex) == ITEMTYPE_POTION then
                local origIcon = ZO_GetItemInfo(bagId, slotIndex)
                if origIcon and POTION_ICON_LOOKUP[origIcon] then
                    local targetIcon = origIcon
                    if enabled then
                        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(
                            GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT), origIcon)
                        if newIcon then
                            targetIcon = newIcon
                        end
                    end
                    if slotData.iconFile ~= targetIcon then
                        slotData.iconFile = targetIcon
                        dirtyCount = dirtyCount + 1
                        if dirtyCount <= SLOT_UPDATE_THRESHOLD then
                            if not dirtySlots then dirtySlots = {} end
                            dirtySlots[dirtyCount] = slotIndex
                        end
                    end
                end
            end
        end

        if dirtyCount > SLOT_UPDATE_THRESHOLD then
            SHARED_INVENTORY:FireCallbacks("FullInventoryUpdate", bagId)
        elseif dirtyCount > 0 then
            for i = 1, dirtyCount do
                local slotIndex = dirtySlots[i]
                SHARED_INVENTORY:FireCallbacks("SlotUpdated", bagId, slotIndex, bagSlots[slotIndex])
            end
        end
    end
end

local function WrapPos1_1Arg(linkFn, a, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(linkFn(a), icon)
        if newIcon then return newIcon, ... end
    end
    return icon, ...
end

local function WrapPos1_2Arg(linkFn, a, b, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(linkFn(a, b), icon)
        if newIcon then return newIcon, ... end
    end
    return icon, ...
end

local function WrapPos2_1Arg(linkFn, a, r1, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(linkFn(a), icon)
        if newIcon then return r1, newIcon, ... end
    end
    return r1, icon, ...
end

local function WrapPos2_2Arg(linkFn, a, b, r1, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(linkFn(a, b), icon)
        if newIcon then return r1, newIcon, ... end
    end
    return r1, icon, ...
end

local function WrapPos2_Alchemy(sB, sS, r1B, r1S, r2B, r2S, r3B, r3S, r1, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(
            GetAlchemyResultingItemLink(sB, sS, r1B, r1S, r2B, r2S, r3B, r3S), icon)
        if newIcon then return r1, newIcon, ... end
    end
    return r1, icon, ...
end

local function WrapPos3_Loot(lootId, r2, icon, ...)
    if icon and POTION_ICON_LOOKUP[icon] and IsEnabled() then
        local newIcon = AbilityIconsFramework.GetPowerPotionIcon(GetLootItemLink(lootId), icon)
        if newIcon then return lootId, r2, newIcon, ... end
    end
    return lootId, r2, icon, ...
end

function AbilityIconsFramework.InitializePowerPotions()
    if AbilityIconsFramework._powerPotionsInitialized then return end
    AbilityIconsFramework._powerPotionsInitialized = true

    ZO_GetItemInfo                                 = GetItemInfo
    ZO_GetItemLinkInfo                             = GetItemLinkInfo
    local ZO_GetSlotTexture                        = GetSlotTexture
    local ZO_GetTradingHouseListingItemInfo        = GetTradingHouseListingItemInfo
    local ZO_GetTradingHouseSearchResultItemInfo   = GetTradingHouseSearchResultItemInfo
    local ZO_GetStoreEntryInfo                     = GetStoreEntryInfo
    local ZO_GetBuybackItemInfo                    = GetBuybackItemInfo
    local ZO_GetLootItemInfo                       = GetLootItemInfo
    local ZO_GetAttachedItemInfo                   = GetAttachedItemInfo
    local ZO_GetTradeItemInfo                      = GetTradeItemInfo
    local ZO_GetLastCraftingResultItemInfo         = GetLastCraftingResultItemInfo
    local ZO_GetAlchemyResultingItemInfo           = GetAlchemyResultingItemInfo

    GetItemInfo                                    = function(bagId, slotIndex)
        return WrapPos1_2Arg(GetBagItemLinkDefault, bagId, slotIndex, ZO_GetItemInfo(bagId, slotIndex))
    end

    GetItemLinkInfo                                = function(itemLink)
        return WrapPos1_1Arg(ReturnItemLink, itemLink, ZO_GetItemLinkInfo(itemLink))
    end

    GetSlotTexture                                 = function(slotIndex, hotbarCategory)
        if hotbarCategory == nil then
            return WrapPos1_1Arg(GetSlotItemLink, slotIndex, ZO_GetSlotTexture(slotIndex))
        end
        return WrapPos1_2Arg(GetSlotItemLink, slotIndex, hotbarCategory, ZO_GetSlotTexture(slotIndex, hotbarCategory))
    end

    GetTradingHouseListingItemInfo                 = function(index)
        return WrapPos1_1Arg(GetTradingHouseListingItemLink, index, ZO_GetTradingHouseListingItemInfo(index))
    end

    GetTradingHouseSearchResultItemInfo            = function(index)
        return WrapPos1_1Arg(GetTradingHouseSearchResultItemLink, index, ZO_GetTradingHouseSearchResultItemInfo(index))
    end

    GetStoreEntryInfo                              = function(entryIndex)
        return WrapPos1_1Arg(GetStoreItemLink, entryIndex, ZO_GetStoreEntryInfo(entryIndex))
    end

    GetBuybackItemInfo                             = function(entryIndex)
        return WrapPos1_1Arg(GetBuybackItemLink, entryIndex, ZO_GetBuybackItemInfo(entryIndex))
    end

    GetLootItemInfo                                = function(lootIndex)
        return WrapPos3_Loot(ZO_GetLootItemInfo(lootIndex))
    end

    GetAttachedItemInfo                            = function(mailId, attachIndex)
        return WrapPos1_2Arg(GetAttachedItemLinkDefault, mailId, attachIndex, ZO_GetAttachedItemInfo(mailId, attachIndex))
    end

    GetTradeItemInfo                               = function(who, tradeIndex)
        return WrapPos2_2Arg(GetTradeItemLinkDefault, who, tradeIndex, ZO_GetTradeItemInfo(who, tradeIndex))
    end

    GetLastCraftingResultItemInfo                  = function(resultIndex)
        return WrapPos2_1Arg(GetLastCraftingResultItemLink, resultIndex, ZO_GetLastCraftingResultItemInfo(resultIndex))
    end

    GetAlchemyResultingItemInfo                    = function(sB, sS, r1B, r1S, r2B, r2S, r3B, r3S)
        return WrapPos2_Alchemy(sB, sS, r1B, r1S, r2B, r2S, r3B, r3S,
            ZO_GetAlchemyResultingItemInfo(sB, sS, r1B, r1S, r2B, r2S, r3B, r3S))
    end

    InitializeTooltipHooks()
end
