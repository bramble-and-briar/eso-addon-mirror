-- SatchelExchangeBagUtils.lua: Pure helpers for backpack, stack and item-use
-- readiness inspection.

local SatchelExchangeBagUtils = {}

---Find the first backpack slot holding the given item id
---@param itemId integer
---@return integer|nil slotIndex
function SatchelExchangeBagUtils.FindItemInBackpack(itemId)
    for slotIndex in ZO_IterateBagSlots(BAG_BACKPACK) do
        if GetItemId(BAG_BACKPACK, slotIndex) == itemId then
            return slotIndex
        end
    end
    return nil
end

---@class SatchelExchangeUnopenedEntry One kind of the game's Unopened items
---@field itemId integer|nil The item's id; nil for the entry that stands for every id not listed
---@field setting string The saved switch that lets it be opened
---@field label string The switch's label on the settings page
---@field itemName string|nil The item's English name in the game, for the tooltip

---@class SatchelExchangeUnopenedGroup A section of the settings page
---@field label string
---@field entries SatchelExchangeUnopenedEntry[]

---The switch for every Unopened item whose id is not listed below. UESP lists
---107 of them (esoitem.uesp.net/itemSearch.php?itemtype=Unopened, read
---2026-11-29): 106 tradeable antiquity leads ("Antiquity Lead: ...", ids
---226994 and 227049-227348; using one grants the lead, which ends its trade
---value) and the Nowhere Key (223701). A kind a later game update adds lands
---here too. They stay shut until the player asks for them.
local UNOPENED_OTHER_SETTING = "openUnopenedOther"

---The game's Unopened items (ITEMTYPE_CONTAINER_STACKABLE) that have a saved
---switch of their own: survey reports, master writs and the treasure map,
---grouped the way the settings page shows them. The game gives every
---Unopened item one item type and one specialized type, so the item id is
---what tells an alchemist survey from a jewelry writ; an id is the same in
---every language. Ids and names are those of UESP's item database
---(esoitem.uesp.net/itemLink.php?itemid=<id>, read 2026-11-29); AutoLoot+
---8.3.4 and Lazy Writ Crafter key on the same ids.
---@type SatchelExchangeUnopenedGroup[]
SatchelExchangeBagUtils.UNOPENED_GROUPS = {
    {
        label = "Unopened survey reports",
        entries = {
            { itemId = 219853, setting = "openSurveyAlchemist", label = "Open Alchemist surveys", itemName = "Unidentified Alchemist Survey Report" },
            { itemId = 219849, setting = "openSurveyBlacksmith", label = "Open Blacksmith surveys", itemName = "Unidentified Blacksmith Survey Report" },
            { itemId = 219850, setting = "openSurveyClothier", label = "Open Clothier surveys", itemName = "Unidentified Clothier Survey Report" },
            { itemId = 219852, setting = "openSurveyEnchanter", label = "Open Enchanter surveys", itemName = "Unidentified Enchanter Survey Report" },
            { itemId = 219854, setting = "openSurveyJewelry", label = "Open Jewelry Crafter surveys", itemName = "Unidentified Jewelry Crafter Survey Report" },
            { itemId = 219851, setting = "openSurveyWoodworker", label = "Open Woodworker surveys", itemName = "Unidentified Woodworker Survey Report" },
        },
    },
    {
        label = "Unopened master writs",
        entries = {
            { itemId = 217922, setting = "openWritAlchemy", label = "Open Alchemy writs", itemName = "Unknown Alchemy Writ" },
            { itemId = 217917, setting = "openWritBlacksmithing", label = "Open Blacksmithing writs", itemName = "Unknown Blacksmithing Writ" },
            { itemId = 217918, setting = "openWritClothier", label = "Open Clothier writs", itemName = "Unknown Clothier Writ" },
            { itemId = 217920, setting = "openWritEnchanting", label = "Open Enchanting writs", itemName = "Unknown Enchanting Writ" },
            { itemId = 217923, setting = "openWritJewelry", label = "Open Jewelry Crafter writs", itemName = "Unknown Jewelry Crafter Writ" },
            { itemId = 217921, setting = "openWritProvisioning", label = "Open Provisioning writs", itemName = "Unknown Provisioning Writ" },
            { itemId = 217919, setting = "openWritWoodworking", label = "Open Woodworking writs", itemName = "Unknown Woodworking Writ" },
        },
    },
    {
        label = "Unopened maps, leads and other",
        entries = {
            { itemId = 224681, setting = "openTreasureMaps", label = "Open treasure maps", itemName = "Unopened Treasure Map" },
            { itemId = nil, setting = UNOPENED_OTHER_SETTING, label = "Open leads and other unopened items", itemName = nil },
        },
    },
}

---@type table<integer, string> itemId -> setting
local unopenedSettingByItemId = {}
for _, group in ipairs(SatchelExchangeBagUtils.UNOPENED_GROUPS) do
    for _, entry in ipairs(group.entries) do
        if entry.itemId then
            unopenedSettingByItemId[entry.itemId] = entry.setting
        end
    end
end

---The saved switch that lets the Unopened item in a backpack slot be opened:
---its own when the item id is a listed kind, the "other" switch for the rest.
---@param slotIndex integer
---@return string setting
function SatchelExchangeBagUtils.GetUnopenedSetting(slotIndex)
    return unopenedSettingByItemId[GetItemId(BAG_BACKPACK, slotIndex)] or UNOPENED_OTHER_SETTING
end

---The specialized types of a container (ITEMTYPE_CONTAINER) that is opened by
---taking everything it holds, which is all the unboxer does: the plain
---container and the event box. Every other specialized type stays shut, the
---ones the game has yet to add included. Two are in use today: the style page
---(using one learns the style) and the treasure map box (below). Of 1,743
---containers in UESP's item database (esoitem.uesp.net, read 2026-12-11),
---1,508 are plain, 231 are event boxes and 4 are treasure map boxes.
---@type table<integer, boolean> specializedItemType -> true
local OPENABLE_CONTAINER_TYPES = {
    [SPECIALIZED_ITEMTYPE_CONTAINER] = true,
    [SPECIALIZED_ITEMTYPE_CONTAINER_EVENT] = true,
}

---The Explorer's Pack treasure map boxes: given once per account at the
---game's launch and drawn from one map at a time ("Once a map is removed, it
---cannot be returned to the box!"), so players keep them boxed for years.
---The game types them as containers of the treasure map kind
---(SPECIALIZED_ITEMTYPE_TROPHY_TREASURE_MAP), which OPENABLE_CONTAINER_TYPES
---already leaves shut; the ids hold should the game ever type them plain,
---since emptying one cannot be undone. Ids and names are those of UESP's item
---database (esoitem.uesp.net/itemLink.php?itemid=<id>, read 2026-12-11).
---@type table<integer, string> itemId -> English item name
local TREASURE_MAP_BOX_NAMES = {
    [45879] = "Covenant Treasure Maps",
    [45880] = "Dominion Treasure Maps",
    [45881] = "Pact Treasure Maps",
    [45882] = "Coldharbour Treasure Map",
}

---What kind of openable container an item is, or nil, from what the game
---says of it. "unopened" is the game's own name for its stackable container
---type: survey reports, master writs, treasure maps, tradeable antiquity
---leads and the Nowhere Key (which of them a slot holds is
---GetUnopenedSetting's answer).
---@param itemType integer
---@param specializedItemType integer
---@param itemId integer
---@return string|nil kind "container" | "unopened" | "geode"
local function GetKind(itemType, specializedItemType, itemId)
    if TREASURE_MAP_BOX_NAMES[itemId] then
        return nil
    end
    if itemType == ITEMTYPE_CONTAINER then
        return OPENABLE_CONTAINER_TYPES[specializedItemType] and "container" or nil
    elseif itemType == ITEMTYPE_CONTAINER_STACKABLE then
        return "unopened"
    elseif itemType == ITEMTYPE_CONTAINER_CURRENCY then
        return "geode"
    end
    return nil
end

---What kind of openable container a backpack slot holds, or nil.
---@param slotIndex integer
---@return string|nil kind "container" | "unopened" | "geode"
function SatchelExchangeBagUtils.GetContainerKind(slotIndex)
    local itemType, specializedItemType = GetItemType(BAG_BACKPACK, slotIndex)
    return GetKind(itemType, specializedItemType, GetItemId(BAG_BACKPACK, slotIndex))
end

---The name of the item in a backpack slot as the game shows it: "<<t:1>>" is
---the game's own item-name format (SI_TOOLTIP_ITEM_NAME), which title-cases
---the raw name and drops its grammar markers.
---@param slotIndex integer
---@return string
function SatchelExchangeBagUtils.GetItemDisplayName(slotIndex)
    return zo_strformat("<<t:1>>", GetItemName(BAG_BACKPACK, slotIndex))
end

---What kind of openable container an item link names, or nil: the same answer
---GetContainerKind gives for the item once it is in the backpack.
---@param itemLink string
---@return string|nil kind "container" | "unopened" | "geode"
function SatchelExchangeBagUtils.GetItemLinkContainerKind(itemLink)
    local itemType, specializedItemType = GetItemLinkItemType(itemLink)
    return GetKind(itemType, specializedItemType, GetItemLinkItemId(itemLink))
end

---Whether opening the container in a backpack slot puts items in the
---backpack. A geode (the game's currency container type) pays out transmute
---crystals, a currency, so it opens on a full bag.
---@param slotIndex integer
---@return boolean
function SatchelExchangeBagUtils.ContentsNeedRoom(slotIndex)
    return SatchelExchangeBagUtils.GetContainerKind(slotIndex) ~= "geode"
end

---Identity of what a backpack slot holds right now: the item instance and how
---many of it. An empty slot reads as "" and 0.
---@param slotIndex integer
---@return string uniqueId
---@return integer stack
function SatchelExchangeBagUtils.GetSlotSignature(slotIndex)
    local uniqueId = GetItemUniqueId(BAG_BACKPACK, slotIndex)
    local stack = GetSlotStackSize(BAG_BACKPACK, slotIndex)
    return uniqueId and Id64ToString(uniqueId) or "", stack
end

-- Scratch set for HasSplitStacks, reused so a poll allocates nothing.
---@type table<integer, boolean>
local partialStacks = {}

---Whether the backpack holds two partial stacks of one item: what the game's
---Stack All would merge. Two slots stack when their item instance ids match,
---the rule the game's own drag-to-stack uses.
---@return boolean
function SatchelExchangeBagUtils.HasSplitStacks()
    ZO_ClearTable(partialStacks)
    for slotIndex in ZO_IterateBagSlots(BAG_BACKPACK) do
        local stack, maxStack = GetSlotStackSize(BAG_BACKPACK, slotIndex)
        if stack > 0 and stack < maxStack then
            local instanceId = GetItemInstanceId(BAG_BACKPACK, slotIndex)
            if instanceId then
                if partialStacks[instanceId] then
                    return true
                end
                partialStacks[instanceId] = true
            end
        end
    end
    return false
end

---Whether the player is back on the plain HUD. The game silently drops
---UseItem requests sent while any other scene (store, loot, a menu) is still
---up or fading out -- the reference autoloot addon gates on exactly this.
---@return boolean
function SatchelExchangeBagUtils.IsHudSceneShowing()
    local scene = SCENE_MANAGER and SCENE_MANAGER:GetCurrentScene()
    local sceneName = scene and scene:GetName()
    return sceneName == "hud" or sceneName == "hudui"
end

---Snapshot everything that gates using (unboxing) a backpack item right now.
---Fills and returns `into` when given, so a polling caller allocates nothing.
---@param slotIndex integer
---@param into SatchelExchangeUseReadiness|nil
---@return SatchelExchangeUseReadiness
function SatchelExchangeBagUtils.GetUseReadiness(slotIndex, into)
    local readiness = into or {}
    readiness.usable, readiness.usableOnlyFromActionSlot = IsItemUsable(BAG_BACKPACK, slotIndex)
    readiness.canInteract = CanInteractWithItem(BAG_BACKPACK, slotIndex)
    readiness.cooldownRemainMs = GetItemCooldownInfo(BAG_BACKPACK, slotIndex)
    readiness.hudScene = SatchelExchangeBagUtils.IsHudSceneShowing()
    readiness.interactionType = GetInteractionType()
    readiness.inCombat = IsUnitInCombat("player")
    readiness.dead = IsUnitDead("player")
    readiness.swimming = IsUnitSwimming("player")
    readiness.looting = IsLooting()
    return readiness
end

---Every gate that is about what the player is doing rather than about the
---particular item.
---@param readiness SatchelExchangeUseReadiness
---@return boolean
local function IsPlayerStateReady(readiness)
    return readiness.hudScene
        and readiness.interactionType == INTERACTION_NONE
        and not readiness.inCombat
        and not readiness.dead
        and not readiness.swimming
        and not readiness.looting
end

---The item's own gates, the cooldown aside. CanInteractWithItem is false for
---every item during an interaction, so it only says something about the item
---once the player's state is ready (see IsBlockedByItem).
---@param readiness SatchelExchangeUseReadiness
---@return boolean
local function IsItemReady(readiness)
    return readiness.usable
        and not readiness.usableOnlyFromActionSlot
        and readiness.canInteract
end

---@param readiness SatchelExchangeUseReadiness
---@return boolean
function SatchelExchangeBagUtils.IsReadyToUse(readiness)
    return IsItemReady(readiness)
        and IsPlayerStateReady(readiness)
        and readiness.cooldownRemainMs == 0
end

---Only the item cooldown stands in the way: the one gate whose end is known.
---@param readiness SatchelExchangeUseReadiness
---@return boolean
function SatchelExchangeBagUtils.IsBlockedByCooldownOnly(readiness)
    return readiness.cooldownRemainMs > 0
        and IsItemReady(readiness)
        and IsPlayerStateReady(readiness)
end

---The item itself refuses use while the player could use items.
---@param readiness SatchelExchangeUseReadiness
---@return boolean
function SatchelExchangeBagUtils.IsBlockedByItem(readiness)
    return not IsItemReady(readiness)
        and IsPlayerStateReady(readiness)
        and readiness.cooldownRemainMs == 0
end

---A number that changes exactly when the set of blocking gates does (the
---cooldown counts as on or off, not by how much is left).
---@param readiness SatchelExchangeUseReadiness
---@return integer
function SatchelExchangeBagUtils.GetBlockKey(readiness)
    return (readiness.usable and 0 or 1)
        + (readiness.usableOnlyFromActionSlot and 2 or 0)
        + (readiness.canInteract and 0 or 4)
        + (readiness.cooldownRemainMs > 0 and 8 or 0)
        + (readiness.hudScene and 0 or 16)
        + (readiness.inCombat and 32 or 0)
        + (readiness.dead and 64 or 0)
        + (readiness.looting and 128 or 0)
        + (readiness.swimming and 256 or 0)
        + readiness.interactionType * 512
end

---@param readiness SatchelExchangeUseReadiness
---@return string
function SatchelExchangeBagUtils.FormatUseReadiness(readiness)
    return string.format("usable=%s onlyFromActionSlot=%s canInteract=%s cooldownMs=%d hudScene=%s interaction=%d inCombat=%s dead=%s swimming=%s looting=%s",
        tostring(readiness.usable),
        tostring(readiness.usableOnlyFromActionSlot),
        tostring(readiness.canInteract),
        readiness.cooldownRemainMs,
        tostring(readiness.hudScene),
        readiness.interactionType,
        tostring(readiness.inCombat),
        tostring(readiness.dead),
        tostring(readiness.swimming),
        tostring(readiness.looting))
end

SatchelExchange.BagUtils = SatchelExchangeBagUtils
