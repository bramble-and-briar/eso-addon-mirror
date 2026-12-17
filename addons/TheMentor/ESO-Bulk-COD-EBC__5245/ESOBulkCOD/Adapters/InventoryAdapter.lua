local EBC = ESOBulkCOD
local A = {}
EBC.InventoryAdapter = A

local function integer(v, minimum)
    return type(v) == "number" and v >= minimum and v <= 9007199254740991 and v == math.floor(v)
end
local function nonempty(v) return type(v) == "string" and v ~= "" end
A.IsInteger = integer

function A.Context()
    local ok, account, world, character, combat, size = pcall(function()
        return GetDisplayName(), GetWorldName(), GetCurrentCharacterId(), IsUnitInCombat("player"), GetBagSize(BAG_BACKPACK)
    end)
    if not ok or not nonempty(account) or not nonempty(world) or not nonempty(character) or not integer(size, 1) or size > 10000 then
        return nil, "CONTEXT_UNAVAILABLE"
    end
    if combat ~= false then return nil, "COMBAT_OR_UNKNOWN" end
    return {account=account, world=world, character=character, size=size}
end

-- Never clears or changes a player's existing draft. Read the actual available slot.
function A.FreeAttachmentSlot()
    if not integer(MAIL_MAX_ATTACHED_ITEMS, 1) or MAIL_MAX_ATTACHED_ITEMS > 100 then return nil, "MAIL_LIMIT_UNKNOWN" end
    for i=1,MAIL_MAX_ATTACHED_ITEMS do
        local ok, _, _, _, count = pcall(GetQueuedItemAttachmentInfo, i)
        if not ok or not integer(count, 0) then return nil, "MAIL_CONTEXT_UNKNOWN" end
        if count == 0 then return i end
    end
    return nil, "NO_FREE_ATTACHMENT_SLOT"
end

-- Group only documented native types. Style pages can also be collectible grants.
local categories = {
    EQUIPMENT = {"ARMOR", "WEAPON"},
    MOTIFS_STYLE_PAGES = {"RACIAL_STYLE_MOTIF"},
    RECIPES_PLANS = {"RECIPE"},
    CONSUMABLES = {"FOOD", "DRINK", "POTION", "POISON", "CONSUMABLE_ABILITY", "SOUL_GEM", "GROUP_REPAIR", "AVA_REPAIR", "CROWN_REPAIR"},
    MATERIALS = {"ADDITIVE", "ARMOR_BOOSTER", "ARMOR_TRAIT", "BLACKSMITHING_BOOSTER", "BLACKSMITHING_MATERIAL",
        "BLACKSMITHING_RAW_MATERIAL", "CLOTHIER_BOOSTER", "CLOTHIER_MATERIAL", "CLOTHIER_RAW_MATERIAL",
        "ENCHANTING_RUNE_ASPECT", "ENCHANTING_RUNE_ESSENCE", "ENCHANTING_RUNE_POTENCY", "ENCHANTMENT_BOOSTER",
        "FISH", "FLAVORING", "FURNISHING_MATERIAL", "INGREDIENT", "JEWELRYCRAFTING_BOOSTER", "JEWELRYCRAFTING_MATERIAL",
        "JEWELRYCRAFTING_RAW_BOOSTER", "JEWELRYCRAFTING_RAW_MATERIAL", "JEWELRY_RAW_TRAIT", "JEWELRY_TRAIT",
        "POISON_BASE", "POTION_BASE", "RAW_MATERIAL", "REAGENT", "SCRIBING_INK", "SPICE", "STYLE_MATERIAL",
        "WEAPON_BOOSTER", "WEAPON_TRAIT", "WOODWORKING_BOOSTER", "WOODWORKING_MATERIAL", "WOODWORKING_RAW_MATERIAL"},
}
local function classify(row)
    for category, names in pairs(categories) do
        for _, name in ipairs(names) do
            if row.itemType == _G["ITEMTYPE_"..name] then return category end
        end
    end
    local ok, use = pcall(GetItemLinkItemUseType, row.link)
    if ok and ITEM_USE_TYPE_COLLECTIBLE_GRANT ~= nil and use == ITEM_USE_TYPE_COLLECTIBLE_GRANT then
        local found, id = pcall(GetItemLinkItemUseReferenceId, row.link)
        if found and integer(id,1) then
            local valid, kind = pcall(GetCollectibleCategoryType,id)
            if valid and COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE ~= nil and kind == COLLECTIBLE_CATEGORY_TYPE_OUTFIT_STYLE then return "MOTIFS_STYLE_PAGES" end
        end
    end
    return "OTHER"
end

local function readSlot(slot, attachmentSlot)
    local bag = BAG_BACKPACK
    local quantity = GetSlotStackSize(bag, slot)
    if not integer(quantity, 0) then return nil, "INVALID_QUANTITY" end
    if quantity == 0 then return nil, "EMPTY" end
    local row = {bag=bag, slot=slot, quantity=quantity, eligible=false}
    row.name = GetItemName(bag, slot)
    row.link = GetItemLink(bag, slot, LINK_STYLE_DEFAULT)
    row.quality = GetItemFunctionalQuality(bag, slot)
    row.displayQuality = GetItemDisplayQuality(bag, slot)
    row.itemType, row.specializedType = GetItemType(bag, slot)
    row.instanceId = GetItemInstanceId(bag, slot)
    local id = GetItemUniqueId(bag, slot)
    if id ~= nil then row.uniqueId = Id64ToString(id) end
    if not nonempty(row.name) or not nonempty(row.link) or not integer(row.quality, 0) or not integer(row.displayQuality, 0)
        or not integer(row.itemType, 0) or not integer(row.specializedType, 0) or row.itemType == ITEMTYPE_NONE then
        row.reason = "ITEM_DATA_UNKNOWN"; return row
    end
    row.category = classify(row)
    row.icon = GetItemLinkIcon(row.link)
    local locked, bound, stolen = IsItemPlayerLocked(bag,slot), IsItemBound(bag,slot), IsItemStolen(bag,slot)
    if locked == true then row.reason = "LOCKED"
    elseif bound == true then row.reason = "BOUND"
    elseif stolen == true then row.reason = "STOLEN"
    elseif locked ~= false or bound ~= false or stolen ~= false then row.reason = "PROTECTION_UNKNOWN"
    elseif not nonempty(row.uniqueId) or not row.uniqueId:match("^%d+$") or not row.uniqueId:find("[1-9]") then row.reason = "IDENTITY_UNKNOWN"
    elseif row.instanceId ~= nil and not integer(row.instanceId, 0) then row.reason = "IDENTITY_UNKNOWN"
    elseif not attachmentSlot then row.reason = "MAIL_CONTEXT_UNKNOWN"
    else
        local can = CanQueueItemAttachment(bag,slot,attachmentSlot)
        if can == true then row.eligible = true; row.reason = "ELIGIBLE_NOW"
        elseif can == false then row.reason = "NOT_ATTACHABLE_NOW"
        else row.reason = "MAIL_ELIGIBILITY_UNKNOWN" end
    end
    return row
end

function A.ReadSlot(slot, attachmentSlot)
    if not integer(slot, 0) then return nil, "INVALID_SLOT" end
    local ok, row, reason = pcall(readSlot, slot, attachmentSlot)
    if not ok then return nil, "SLOT_READ_FAILED" end
    return row, reason
end
