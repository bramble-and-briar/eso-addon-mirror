-- LibGuildWeekStats - categorization of sold items
-- Main category = the game's inventory filter (weapons, armor, jewelry, consumables, materials, ...)
-- Sub category = weapon type, armor type, jewelry slot or item type
-- Only language independent keys are stored, the labels come from the game at display time.

local lib = LibGuildWeekStats
local internal = lib.internal

local IGNORED_FILTERS = {}
local FILTER_ORDER = {}

local function SetupFilters()
    if next(FILTER_ORDER) then return end
    IGNORED_FILTERS[ITEMFILTERTYPE_QUEST] = true
    IGNORED_FILTERS[ITEMFILTERTYPE_JUNK] = true
    IGNORED_FILTERS[ITEMFILTERTYPE_ALL] = true
    local order = {
        ITEMFILTERTYPE_WEAPONS, ITEMFILTERTYPE_ARMOR, ITEMFILTERTYPE_JEWELRY, ITEMFILTERTYPE_CONSUMABLE,
        ITEMFILTERTYPE_CRAFTING, ITEMFILTERTYPE_FURNISHING, ITEMFILTERTYPE_MISCELLANEOUS, ITEMFILTERTYPE_COMPANION,
    }
    for i, filterType in pairs(order) do
        FILTER_ORDER[filterType] = i
    end
end

local MISC_KEY = "misc"

--- Returns the main and sub category keys of an item.
--- @return string mainKey e.g. "f1" (filter type 1) or "misc"
--- @return string subKey e.g. "w3" (weapon type), "a2" (armor type), "e6" (equip slot), "t29" (item type)
function lib:GetItemCategoryKeys(itemLink)
    SetupFilters()
    local mainKey = MISC_KEY
    local filters = { GetItemLinkFilterTypeInfo(itemLink) }
    for _, filterType in ipairs(filters) do
        if filterType and filterType ~= 0 and not IGNORED_FILTERS[filterType] then
            mainKey = "f" .. filterType
            break
        end
    end

    local itemType = GetItemLinkItemType(itemLink)
    local subKey = "t" .. tostring(itemType or 0)
    if itemType == ITEMTYPE_WEAPON then
        subKey = "w" .. tostring(GetItemLinkWeaponType(itemLink))
    elseif itemType == ITEMTYPE_ARMOR then
        local equipType = GetItemLinkEquipType(itemLink)
        local armorType = GetItemLinkArmorType(itemLink)
        if equipType == EQUIP_TYPE_NECK or equipType == EQUIP_TYPE_RING then
            subKey = "e" .. tostring(equipType)
        elseif armorType and armorType ~= ARMORTYPE_NONE then
            subKey = "a" .. tostring(armorType)
        else
            subKey = "e" .. tostring(equipType or 0)
        end
    end
    return mainKey, subKey
end

local function Translate(prefix, value)
    local text = GetString(prefix, value)
    if text and text ~= "" then return zo_strformat("<<C:1>>", text) end
    return nil
end

--- Display name of a main category
function lib:GetCategoryLabel(mainKey)
    local filterType = tonumber(mainKey:match("^f(%d+)$") or "")
    if filterType then
        return Translate("SI_ITEMFILTERTYPE", filterType) or ("Filter " .. filterType)
    end
    return Translate("SI_ITEMFILTERTYPE", ITEMFILTERTYPE_MISCELLANEOUS) or "Miscellaneous"
end

--- Display name of a sub category
function lib:GetSubCategoryLabel(subKey)
    local prefix, value = subKey:match("^(%a)(%d+)$")
    value = tonumber(value)
    if not prefix or not value then return "?" end
    if prefix == "w" then
        return Translate("SI_WEAPONTYPE", value) or "?"
    elseif prefix == "a" then
        return Translate("SI_ARMORTYPE", value) or "?"
    elseif prefix == "e" then
        return Translate("SI_EQUIPTYPE", value) or "?"
    end
    if value == 0 then return "Other" end
    return Translate("SI_ITEMTYPE", value) or "?"
end

--- Sort order of the main categories, same as in the inventory
function lib:GetCategorySortIndex(mainKey)
    SetupFilters()
    local filterType = tonumber(mainKey:match("^f(%d+)$") or "")
    return filterType and FILTER_ORDER[filterType] or 99
end

--- Adds a sale to the category table of a week
function internal.AddSaleToCategories(sales, itemLink, quantity, price)
    sales.categories = sales.categories or {}
    local mainKey, subKey = lib:GetItemCategoryKeys(itemLink)
    local main = sales.categories[mainKey]
    if not main then
        main = { c = 0, q = 0, v = 0, sub = {} }
        sales.categories[mainKey] = main
    end
    main.c = main.c + 1
    main.q = main.q + quantity
    main.v = main.v + price
    local sub = main.sub[subKey]
    if not sub then
        sub = { c = 0, q = 0, v = 0 }
        main.sub[subKey] = sub
    end
    sub.c = sub.c + 1
    sub.q = sub.q + quantity
    sub.v = sub.v + price
end
