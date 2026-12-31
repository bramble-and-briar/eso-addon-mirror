-- Where's My Stuff?
-- Core: remembers what is stored where, and searches it.

WheresMyStuff = {}
local WMS = WheresMyStuff

WMS.name = "WheresMyStuff"
WMS.title = "Where's My Stuff?"

-- Runs something safely. If it goes wrong the box shows what happened, instead of breaking.
function WMS.Try(what, action, ...)
    local ok, message = pcall(action, ...)
    if not ok then
        WMS.lastError = what .. ": " .. tostring(message)
        if WMS.Blurb then pcall(WMS.Blurb.ShowError, WMS.Blurb, WMS.lastError) end
    end
    return ok
end

ZO_CreateStringId("SI_WHERESMYSTUFF_TITLE", WMS.title)
ZO_CreateStringId("SI_BINDING_NAME_WHERESMYSTUFF_OPEN", "Open Where's My Stuff?")

local FLUSH_DELAY_MS = 2000     -- wait for looting/moving to settle before saving a bag

-- How much work is done per frame. Kept small so the game never hitches.
local SLOTS_PER_FRAME = 40
local OPEN_BUDGET = { entries = 400, newItems = 60, moves = 2000 }      -- while the box is open and waiting
local QUIET_BUDGET = { entries = 60, newItems = 6, moves = 250 }        -- in the background

local store             -- saved data for this server + account
local places            -- store.places
local currentCharId
local dirtyBags = {}
local flushPending = false
local indexStale = true
local rows = {}

------------------------------------------------------------------------
-- Compact item links (keeps the saved file small, which matters on console)
------------------------------------------------------------------------

local packCache = {}

local function Pack(link)
    local cached = packCache[link]
    if cached then return cached end

    local body = link:match("^|H%d:item:([%d:%-]+)|h")
    local packed
    if not body then
        packed = link
    else
        local out, zeros = {}, 0
        local function FlushZeros()
            if zeros > 2 then
                out[#out + 1] = "z" .. zeros
            else
                for _ = 1, zeros do out[#out + 1] = "0" end
            end
            zeros = 0
        end
        for field in body:gmatch("[^:]+") do
            if field == "0" then
                zeros = zeros + 1
            else
                FlushZeros()
                out[#out + 1] = field
            end
        end
        FlushZeros()
        packed = table.concat(out, ":")
    end
    packCache[link] = packed
    return packed
end
WMS.Pack = Pack

local function Unpack(packed)
    if packed:sub(1, 1) == "|" then return packed end
    local body = packed:gsub("z(%d+)", function(count)
        return ("0:"):rep(tonumber(count) - 1) .. "0"
    end)
    return "|H0:item:" .. body .. "|h|h"
end
WMS.Unpack = Unpack

------------------------------------------------------------------------
-- Reading bags
------------------------------------------------------------------------

local function AddItem(items, link, count)
    if link and link ~= "" then
        local key = Pack(link)
        items[key] = (items[key] or 0) + count
    end
end

local function SavePlace(key, items)
    places[key] = { t = GetTimeStamp(), i = items }
    indexStale = true
end

local function InOwnHouse()
    return GetCurrentZoneHouseId() ~= 0 and IsOwnerOfCurrentHouse()
end

local function AddSlot(items, bagId, slotIndex)
    local count = GetSlotStackSize(bagId, slotIndex)
    if count > 0 then
        AddItem(items, GetItemLink(bagId, slotIndex, LINK_STYLE_DEFAULT), count)
    end
end

-- all at once; only used behind loading screens
local function ReadBagNow(bagId)
    local items = {}
    for slotIndex in ZO_IterateBagSlots(bagId) do AddSlot(items, bagId, slotIndex) end
    return items
end

------------------------------------------------------------------------
-- Reading jobs: every bag is read a few slots per frame, one after another
------------------------------------------------------------------------

local JOBS_NAME = WMS.name .. "Jobs"
local jobs = {}
local build                 -- the list being put together, if any
local isWaiting = false     -- the box is open and waiting for the list

local function JobsTick()
    -- never read bags in a fight, unless you're waiting for the answer
    if IsUnitInCombat("player") and not isWaiting then return end
    local job = jobs[1]
    if not job then
        EVENT_MANAGER:UnregisterForUpdate(JOBS_NAME)
        return
    end
    -- left the house or switched guild halfway: forget it, it will be read again next time
    if job.isValid and not job.isValid() then
        table.remove(jobs, 1)
        return
    end
    for _ = 1, SLOTS_PER_FRAME do
        job.position = job.advance(job.state, job.position)
        if job.position == nil then
            table.remove(jobs, 1)
            job.finish(job.items)
            return
        end
        job.read(job.items, job.position)
    end
end

-- calls tick() every frame; if something goes wrong it stops and reports it once instead of every frame
local function RunSafely(name, tick, onFail)
    EVENT_MANAGER:RegisterForUpdate(name, 0, function()
        local ok, message = pcall(tick)
        if not ok then
            EVENT_MANAGER:UnregisterForUpdate(name)
            onFail()
            WMS.Try("Reading your items", error, message)
        end
    end)
end

local function AddJob(key, job)
    job.key, job.items = key, {}
    if key:sub(1, 5) ~= "live:" then indexStale = true end      -- a search must wait for this
    for index, other in ipairs(jobs) do
        if other.key == key then
            jobs[index] = job       -- start over with fresh contents
            return
        end
    end
    jobs[#jobs + 1] = job
    if #jobs == 1 then
        RunSafely(JOBS_NAME, JobsTick, function() jobs = {} end)
    end
end

local function QueueBag(key, bagId, finish, isValid)
    local advance, state, first = ZO_IterateBagSlots(bagId)
    AddJob(key,
    {
        advance = advance, state = state, position = first, isValid = isValid,
        read = function(items, slotIndex) AddSlot(items, bagId, slotIndex) end,
        finish = finish or function(items) SavePlace(key, items) end,
    })
end

local function QueueCompanion()
    if HasActiveCompanion() then
        local companionId = GetActiveCompanionDefId()
        QueueBag("m:" .. companionId, BAG_COMPANION_WORN, nil, function() return HasActiveCompanion() and GetActiveCompanionDefId() == companionId end)
    end
end

local function QueueHouseBank(bagId)
    local collectibleId = GetCollectibleForBag(bagId)
    if collectibleId ~= 0 and IsCollectibleUnlocked(collectibleId) then
        QueueBag("s:" .. bagId, bagId, nil, InOwnHouse)
    end
end

local function QueuePlacedFurniture()
    local houseId = GetCurrentZoneHouseId()
    AddJob("h:" .. houseId,
    {
        advance = function(_, furnitureId) return GetNextPlacedHousingFurnitureId(furnitureId) end,
        isValid = function() return GetCurrentZoneHouseId() == houseId and IsOwnerOfCurrentHouse() end,
        read = function(items, furnitureId)
            local itemLink = GetPlacedFurnitureLink(furnitureId, LINK_STYLE_DEFAULT)
            AddItem(items, itemLink, 1)
        end,
        finish = function(items) SavePlace("h:" .. houseId, items) end,
    })
end

local function QueueGuildBank()
    local guildId = GetSelectedGuildBankId()
    if guildId and guildId ~= 0 then
        QueueBag("g:" .. guildId, BAG_GUILDBANK, nil, function() return GetSelectedGuildBankId() == guildId end)
    end
end

local function QueueStoreListings()
    local guildId = GetCurrentTradingHouseGuildDetails()
    if not guildId or guildId == 0 then return end
    AddJob("t:" .. guildId,
    {
        advance = function(_, index)
            index = (index or 0) + 1
            if index <= GetNumTradingHouseListings() then return index end
        end,
        isValid = function() return GetCurrentTradingHouseGuildDetails() == guildId end,
        read = function(items, index)
            local _, _, _, count = GetTradingHouseListingItemInfo(index)
            AddItem(items, GetTradingHouseListingItemLink(index, LINK_STYLE_DEFAULT), math.max(1, count or 1))
        end,
        finish = function(items) SavePlace("t:" .. guildId, items) end,
    })
end

-- things still attached to a letter you've opened; cash-on-delivery isn't yours yet
local function SaveMail(mailId)
    local key = "x:" .. Id64ToString(mailId)
    local attachments, _, codAmount = GetMailAttachmentInfo(mailId)
    if attachments == 0 or codAmount > 0 then
        if places[key] then
            places[key] = nil
            indexStale = true
        end
        return
    end
    local items = {}
    for index = 1, attachments do
        local _, count = GetAttachedItemInfo(mailId, index)
        AddItem(items, GetAttachedItemLink(mailId, index, LINK_STYLE_DEFAULT), math.max(1, count or 1))
    end
    if next(items) then SavePlace(key, items) end
end

local function ForgetMail(mailId)
    local key = "x:" .. Id64ToString(mailId)
    if places[key] then
        places[key] = nil
        indexStale = true
    end
end

------------------------------------------------------------------------
-- Noticing changes
------------------------------------------------------------------------

local FLUSH_NAME = WMS.name .. "Flush"

local function QueueDirtyBags()
    local dirty = dirtyBags
    dirtyBags = {}

    if dirty[BAG_BACKPACK] then QueueBag("c:" .. currentCharId, BAG_BACKPACK) end
    if dirty[BAG_WORN] then QueueBag("w:" .. currentCharId, BAG_WORN) end
    if dirty[BAG_COMPANION_WORN] then QueueCompanion() end
    if dirty[BAG_GUILDBANK] then QueueGuildBank() end

    if InOwnHouse() then
        for bagId = BAG_HOUSE_BANK_ONE, BAG_HOUSE_BANK_TEN do
            if dirty[bagId] or dirty.house then QueueHouseBank(bagId) end
        end
        if dirty[BAG_FURNITURE_VAULT] or dirty.house then QueueBag("v", BAG_FURNITURE_VAULT, nil, InOwnHouse) end
        if dirty.placed or dirty.house then QueuePlacedFurniture() end
    end
end

local function Flush()
    if IsUnitInCombat("player") then return end     -- try again on the next tick
    EVENT_MANAGER:UnregisterForUpdate(FLUSH_NAME)
    flushPending = false
    QueueDirtyBags()
end

local function MarkDirty(what)
    indexStale = true
    -- The bank and craft bag can be read live from anywhere, so they never need saving.
    if what == BAG_BANK or what == BAG_SUBSCRIBER_BANK or what == BAG_VIRTUAL then return end
    dirtyBags[what] = true
    if not flushPending then
        flushPending = true
        EVENT_MANAGER:RegisterForUpdate(FLUSH_NAME, FLUSH_DELAY_MS, Flush)
    end
end

------------------------------------------------------------------------
-- Place names
------------------------------------------------------------------------

local characterNames = {}
local characterClasses = {}

local function RefreshCharacters()
    local count = GetNumCharacters()
    for index = 1, count do
        local name, _, _, classId, _, _, id = GetCharacterInfo(index)
        characterClasses[id] = classId
        characterNames[id] = zo_strformat("<<1>>", name)
    end
    return count
end

local function Clean(text)
    return zo_strformat("<<1>>", text)
end

-- returns full name, sort order, and a short note
local function DescribePlace(key)
    if key == "bank" then return "Bank", 3, "any toon" end
    if key == "craft" then return "Craft Bag", 4, "any toon" end
    if key == "mail" then return "Mailbox", 4, "any toon" end
    if key == "col" then return "Collections", 7, "any toon" end
    if key == "v" then return "Furnishing Vault", 6, "home" end

    local kind, id = key:match("^(%a):(.+)$")
    if kind == "c" then
        return characterNames[id] or "Another toon", id == currentCharId and 2 or 5, "backpack"
    elseif kind == "w" then
        return characterNames[id] or "Another toon", id == currentCharId and 1 or 5, "wearing"
    elseif kind == "m" then
        return Clean(GetCompanionName(tonumber(id))), 5, "companion"
    elseif kind == "s" then
        local collectibleId = GetCollectibleForBag(tonumber(id))
        local name = GetCollectibleNickname(collectibleId)
        if name == "" then name = GetCollectibleName(collectibleId) end
        return Clean(name), 6, "home chest"
    elseif kind == "g" then
        return GetGuildName(tonumber(id)), 8, "guild bank"
    elseif kind == "t" then
        return GetGuildName(tonumber(id)), 8, "your listing"
    elseif kind == "h" then
        return Clean(GetCollectibleName(GetCollectibleIdForHouse(tonumber(id)))), 7, "placed"
    end
    return "Unknown", 9, ""
end

-- the game's own icon for a place: class icon for toons, bank / bag / house icons for the rest
local PLACE_ICONS =
{
    bank = "EsoUI/Art/Tooltips/icon_bank.dds",
    craft = "EsoUI/Art/Tooltips/icon_craft_bag.dds",
    v = "EsoUI/Art/Tooltips/icon_furniture_vault.dds",
    s = "EsoUI/Art/Tooltips/icon_house_bank.dds",
    h = "EsoUI/Art/Tooltips/icon_house_bank.dds",
    t = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_guilds.dds",
    mail = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_mail.dds",
    col = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_collections.dds",
    g = "EsoUI/Art/MenuBar/Gamepad/gp_playerMenu_icon_guilds.dds",
}

function WMS.GetPlaceIcon(key)
    if PLACE_ICONS[key] then return PLACE_ICONS[key] end
    local kind, id = key:match("^(%a):(.+)$")
    if kind == "c" or kind == "w" then
        return ZO_GetGamepadClassIcon(characterClasses[id]) or "EsoUI/Art/Tooltips/icon_bag.dds"
    elseif kind == "m" then
        return GetCollectibleIcon(GetCompanionCollectibleId(tonumber(id)))
    end
    return PLACE_ICONS[kind]
end

-- "checked 3 days ago" for places that can't be read right now
function WMS.GetPlaceAge(key)
    if key == "bank" or key == "craft" or key == "c:" .. currentCharId or key == "w:" .. currentCharId then
        return nil
    end
    local place = places[key]
    if place then
        return ZO_FormatDurationAgo(math.max(0, GetTimeStamp() - place.t))
    end
end

-- how many toons are known, out of how many, and the names of the ones still to visit
function WMS.GetCharactersChecked()
    local total, missing = RefreshCharacters(), {}
    for id, name in pairs(characterNames) do
        if not places["c:" .. id] then missing[#missing + 1] = name end
    end
    table.sort(missing)
    return total - #missing, total, missing
end

------------------------------------------------------------------------
-- Item details (worked out once per item, then kept for the session)
------------------------------------------------------------------------

local infoCache = {}

local MATERIAL_FILTERS =
{
    [ITEMFILTERTYPE_CRAFTING] = true, [ITEMFILTERTYPE_BLACKSMITHING] = true, [ITEMFILTERTYPE_CLOTHING] = true,
    [ITEMFILTERTYPE_WOODWORKING] = true, [ITEMFILTERTYPE_JEWELRYCRAFTING] = true, [ITEMFILTERTYPE_ALCHEMY] = true,
    [ITEMFILTERTYPE_ENCHANTING] = true, [ITEMFILTERTYPE_PROVISIONING] = true, [ITEMFILTERTYPE_STYLE_MATERIALS] = true,
    [ITEMFILTERTYPE_TRAIT_ITEMS] = true,
}

local TYPE_CATEGORIES =
{
    [ITEMTYPE_FOOD] = "food", [ITEMTYPE_DRINK] = "food",
    [ITEMTYPE_POTION] = "potions", [ITEMTYPE_POISON] = "potions",
    [ITEMTYPE_FURNISHING] = "furniture",
    [ITEMTYPE_RECIPE] = "recipes", [ITEMTYPE_RACIAL_STYLE_MOTIF] = "recipes",
}

-- extra words people type for each kind of thing
local CATEGORY_WORDS =
{
    weapons = "weapon weapons gear", armor = "armor armour gear", jewelry = "jewelry jewellery gear",
    food = "food foods drink drinks buff food", potions = "potion potions pots poison poisons",
    furniture = "furniture furnishing furnishings housing decor", materials = "material materials mats crafting",
    recipes = "recipe recipes motif motifs style", other = "",
}

local QUALITY_WORDS = { [0] = "grey", "white", "green", "blue", "purple", "gold", "orange mythic" }

local function GetCategory(link, equipType, weaponType, armorType, itemType)
    if equipType == EQUIP_TYPE_NECK or equipType == EQUIP_TYPE_RING then return "jewelry" end
    if weaponType == WEAPONTYPE_SHIELD or armorType ~= ARMORTYPE_NONE then return "armor" end
    if weaponType ~= WEAPONTYPE_NONE then return "weapons" end
    if TYPE_CATEGORIES[itemType] then return TYPE_CATEGORIES[itemType] end

    local filters = { GetItemLinkFilterTypeInfo(link) }
    for _, filter in ipairs(filters) do
        if filter == ITEMFILTERTYPE_FURNISHING then return "furniture" end
    end
    for _, filter in ipairs(filters) do
        if MATERIAL_FILTERS[filter] then return "materials" end
    end
    return "other"
end

-- "Seating", "Lighting" and so on
local function GetFurnitureKind(furnitureDataId)
    if not furnitureDataId or furnitureDataId == 0 then return end
    local categoryId, subcategoryId = GetFurnitureDataCategoryInfo(furnitureDataId)
    local category = categoryId and GetFurnitureCategoryInfo(categoryId)
    local subcategory = subcategoryId and GetFurnitureCategoryInfo(subcategoryId)
    if category == "" then category = nil end
    if subcategory == "" then subcategory = nil end
    return subcategory or category, category
end

-- lower case, and ignore apostrophes so "mothers sorrow" finds "Mother's Sorrow"
local function Normalize(text)
    text = zo_strlower(text)
    text = text:gsub("'", "")
    text = text:gsub("\226\128\153", "")
    return text
end

local function ReadInfo(packed)
    local link = Unpack(packed)
    local name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetItemLinkName(link))
    if name == "" then return false end
    local quality = GetItemLinkDisplayQuality(link)
    local trait = GetItemLinkTraitType(link)
    local equipType = GetItemLinkEquipType(link)
    local weaponType = GetItemLinkWeaponType(link)
    local armorType = GetItemLinkArmorType(link)
    local itemType = GetItemLinkItemType(link)
    local hasSet, setName = GetItemLinkSetInfo(link, false)
    local category = GetCategory(link, equipType, weaponType, armorType, itemType)
    local isGear = category == "weapons" or category == "armor" or category == "jewelry"

    local words = { name, GetString("SI_ITEMDISPLAYQUALITY", quality), QUALITY_WORDS[quality] or "", GetString("SI_ITEMTYPE", itemType), CATEGORY_WORDS[category] }
    local function Add(word) words[#words + 1] = word end
    local kind
    if isGear then
        if armorType ~= ARMORTYPE_NONE then Add(GetString("SI_ARMORTYPE", armorType)) end
        if weaponType ~= WEAPONTYPE_NONE then
            Add(GetString("SI_WEAPONTYPE", weaponType))
        else
            Add(GetString("SI_EQUIPTYPE", equipType))
        end
        if trait ~= ITEM_TRAIT_TYPE_NONE then Add(GetString("SI_ITEMTRAITTYPE", trait)) end
    elseif category == "furniture" then
        local mainKind
        kind, mainKind = GetFurnitureKind(GetItemLinkFurnitureDataId(link))
        Add(kind or "")
        Add(mainKind or "")
    elseif category == "food" or category == "potions" then
        -- so "max health" or "spell power" finds the right food and potions
        local hasAbility, _, description = GetItemLinkOnUseAbilityInfo(link)
        if hasAbility then Add(description) end
        for index = 1, GetMaxTraits() do
            local hasTraitAbility, traitDescription = GetItemLinkTraitOnUseAbilityInfo(link, index)
            if hasTraitAbility then Add(traitDescription) end
        end
    end
    if hasSet then
        Add(zo_strformat("<<1>>", setName))
        Add("set sets")
    end
    if not isGear and not kind then kind = GetString("SI_ITEMTYPE", itemType) end

    return
    {
        link = link,
        name = name,
        icon = GetItemLinkIcon(link),
        quality = quality,
        category = category,
        hasSet = hasSet,
        traitType = trait,
        trait = isGear and (trait ~= ITEM_TRAIT_TYPE_NONE and GetString("SI_ITEMTRAITTYPE", trait) or "None") or nil,
        kind = kind,
        nameKey = Normalize(name),
        words = Normalize(table.concat(words, " ")),
        -- crafting materials carry different details in the craft bag than elsewhere, so match them by item
        group = CanItemLinkBeVirtual(link) and "item|" .. GetItemLinkItemId(link) or table.concat({ name, trait, quality, GetItemLinkRequiredLevel(link), GetItemLinkRequiredChampionPoints(link) }, "|"),
    }
end

-- returns details (false if the game doesn't know the item any more), and whether they had to be looked up
local function GetInfo(packed)
    local info = infoCache[packed]
    if info ~= nil then return info, false end
    local ok, result = pcall(ReadInfo, packed)
    info = ok and result or false
    infoCache[packed] = info
    return info, true
end

------------------------------------------------------------------------
-- Building the searchable list, a little per frame so nothing hitches
------------------------------------------------------------------------

local BUILD_NAME = WMS.name .. "Build"

local function PlaceSort(left, right)
    if left.order ~= right.order then return left.order < right.order end
    return left.name < right.name
end

local function RowSort(left, right)
    if left.nameKey ~= right.nameKey then return left.nameKey < right.nameKey end
    local leftQuality, rightQuality = left.quality or 0, right.quality or 0
    if leftQuality ~= rightQuality then return leftQuality > rightQuality end
    return left.group < right.group
end

local setNames          -- every set in the sticker book, read once
local hasList = false   -- there is a finished list to search

local function AddRow(info)
    local row = { link = info.link, name = info.name, icon = info.icon, quality = info.quality, category = info.category, hasSet = info.hasSet,
        trait = info.trait, traitType = info.traitType, kind = info.kind, nameKey = info.nameKey, words = info.words, group = info.group,
        total = 0, places = {}, byPlace = {} }
    build.groups[info.group] = row
    build.rows[#build.rows + 1] = row
    return row
end

local function BuildAddItem(key, packed, count)
    local info, isNew = GetInfo(packed)
    if not info then return isNew end
    local row = build.groups[info.group] or AddRow(info)
    if info.quality > row.quality then row.quality, row.link, row.icon = info.quality, info.link, info.icon end
    local spot = row.byPlace[key]
    if not spot then
        local placeInfo = build.placeInfo[key]
        spot = { key = key, name = placeInfo.name, order = placeInfo.order, note = placeInfo.note, count = 0 }
        row.byPlace[key] = spot
        row.places[#row.places + 1] = spot
    end
    spot.count = spot.count + count
    row.total = row.total + count
    return isNew
end

local function QueuePlace(key, items)
    if not build or not next(items) then return end
    local name, order, note = DescribePlace(key)
    build.placeInfo[key] = { name = name, order = order, note = note, search = Normalize(name) }
    build.queue[#build.queue + 1] = { key = key, items = items }
end

-- Each step is called once per frame until it returns true.
local BUILD_STEPS =
{
    -- save anything that just moved
    function()
        if not build.flushed then
            build.flushed = true
            QueueDirtyBags()
        end
        if #jobs > 0 then return false end
        indexStale = false      -- from here on, anything that moves makes the list out of date again
        QueueBag("live:bank", BAG_BANK, function(items) QueuePlace("bank", items) end)
        QueueBag("live:bank2", BAG_SUBSCRIBER_BANK, function(items) QueuePlace("bank", items) end)
        QueueBag("live:craft", BAG_VIRTUAL, function(items) QueuePlace("craft", items) end)
        return true
    end,

    function()
        if #jobs > 0 then return false end
        for key, place in pairs(places) do
            QueuePlace(key:sub(1, 2) == "x:" and "mail" or key, place.i)
        end
        return true
    end,

    -- set names for the sticker book, once per session
    function(budget)
        if setNames and not build.readingSets then return true end
        if not build.readingSets then
            setNames, build.readingSets = {}, true
        end
        for _ = 1, budget.newItems do
            build.lastSet = GetNextItemSetCollectionId(build.lastSet)
            if not build.lastSet then
                build.readingSets = nil
                return true
            end
            local name = zo_strformat("<<1>>", GetItemSetName(build.lastSet))
            setNames[#setNames + 1] = { id = build.lastSet, name = name, search = Normalize(name) }
        end
        return false
    end,

    -- furniture from your collections, like trophies, busts and crown furnishings
    function(budget)
        build.collectible = build.collectible or 0
        if not build.collectibles then
            build.collectibles = GetTotalCollectiblesByCategoryType(COLLECTIBLE_CATEGORY_TYPE_FURNITURE)
            build.placeInfo.col = { name = (DescribePlace("col")), order = 7, search = "collections" }
        end
        for _ = 1, budget.newItems * 2 do
            build.collectible = build.collectible + 1
            if build.collectible > build.collectibles then return true end
            local collectibleId = GetCollectibleIdFromType(COLLECTIBLE_CATEGORY_TYPE_FURNITURE, build.collectible)
            if IsCollectibleUnlocked(collectibleId) then
                local name = Clean(GetCollectibleName(collectibleId))
                local kind = GetFurnitureKind(GetCollectibleFurnitureDataId(collectibleId)) or GetString("SI_ITEMTYPE", ITEMTYPE_FURNISHING)
                local row = AddRow({ name = name, icon = GetCollectibleIcon(collectibleId), category = "furniture", kind = kind,
                    nameKey = Normalize(name), words = Normalize(name .. " " .. kind .. " " .. CATEGORY_WORDS.furniture), group = "col|" .. collectibleId })
                row.total = 1
                row.places[1] = { key = "col", name = "Collections", order = 7, note = "any toon", count = 1 }
            end
        end
        return false
    end,

    -- every item in every place
    function(budget)
        local entries, newItems = 0, 0
        while build.queueIndex <= #build.queue do
            local place = build.queue[build.queueIndex]
            local packed, count = next(place.items, build.lastPacked)
            if packed then
                build.lastPacked = packed
                entries = entries + 1
                if BuildAddItem(place.key, packed, count) then newItems = newItems + 1 end
                if entries >= budget.entries or newItems >= budget.newItems then return false end
            else
                build.lastPacked = nil
                build.queueIndex = build.queueIndex + 1
            end
        end
        return true
    end,

    -- put each item's places in order
    function(budget)
        build.finished = build.finished or 0
        for _ = 1, budget.entries do
            build.finished = build.finished + 1
            local row = build.rows[build.finished]
            if not row then return true end
            if #row.places > 1 then table.sort(row.places, PlaceSort) end
            local words = { row.words }
            for _, spot in ipairs(row.places) do words[#words + 1] = build.placeInfo[spot.key].search end
            row.words = table.concat(words, " ")
            row.byPlace = nil
        end
        return false
    end,

    -- sort by name in short runs, then merge the runs together
    function(budget)
        local RUN = 64
        local source = build.rows
        build.sorted = build.sorted or 0
        local moves = 0
        while build.sorted < #source do
            local first, run = build.sorted, {}
            for index = 1, math.min(RUN, #source - first) do run[index] = source[first + index] end
            table.sort(run, RowSort)
            for index = 1, #run do source[first + index] = run[index] end
            build.sorted = first + RUN
            moves = moves + RUN * 4
            if moves >= budget.moves then return false end
        end

        local merge = build.merge
        if not merge then
            merge = { size = RUN, target = {}, start = 1 }
            build.merge = merge
        end
        while merge.size < #source do
            if not merge.left then
                merge.left, merge.right = merge.start, merge.start + merge.size
                merge.leftEnd = math.min(merge.right, #source + 1)
                merge.rightEnd = math.min(merge.right + merge.size, #source + 1)
            end
            local target = merge.target
            while merge.left < merge.leftEnd or merge.right < merge.rightEnd do
                local takeLeft = merge.right >= merge.rightEnd or (merge.left < merge.leftEnd and not RowSort(source[merge.right], source[merge.left]))
                if takeLeft then
                    target[#target + 1] = source[merge.left]
                    merge.left = merge.left + 1
                else
                    target[#target + 1] = source[merge.right]
                    merge.right = merge.right + 1
                end
                moves = moves + 1
                if moves >= budget.moves then return false end
            end
            merge.left = nil
            merge.start = merge.start + merge.size * 2
            if merge.start > #source then
                build.rows, source = target, target
                merge.target, merge.start, merge.size = {}, 1, merge.size * 2
            end
        end
        return true
    end,
}

local function FinishBuild(newRows)
    EVENT_MANAGER:UnregisterForUpdate(BUILD_NAME)
    local callbacks = build.callbacks
    build = nil
    if newRows then
        rows = newRows
        hasList = true
    else
        indexStale = true
    end
    if #callbacks > 0 then isWaiting = false end
    for _, done in ipairs(callbacks) do done() end
end

local function BuildTick()
    if IsUnitInCombat("player") and not isWaiting then return end
    if BUILD_STEPS[build.step](isWaiting and OPEN_BUDGET or QUIET_BUDGET) then
        build.step = build.step + 1
        if build.step > #BUILD_STEPS then FinishBuild(build.rows) end
    end
end

-- Calls callback() once the list is up to date (straight away if nothing changed).
-- Without a callback it gets ready quietly in the background.
function WMS.Prepare(callback)
    if callback then isWaiting = true end
    if build then
        if callback then build.callbacks[#build.callbacks + 1] = callback end
        return
    end
    if not indexStale then
        isWaiting = false
        if callback then callback() end
        return
    end
    RefreshCharacters()
    build = { groups = {}, rows = {}, placeInfo = {}, queue = {}, queueIndex = 1, step = 1, callbacks = { callback } }
    RunSafely(BUILD_NAME, BuildTick, function() FinishBuild(nil) end)
end

-- the box was closed; go back to working quietly
function WMS.StopWaiting()
    isWaiting = false
    if build then build.callbacks = {} end
end

function WMS.HasList()
    return hasList
end

-- 0 to 100
function WMS.GetProgress()
    if not build then return 100 end
    if build.step < 5 then return build.step * 3 end
    if build.step > 5 then return 90 end
    return 12 + math.floor(78 * (build.queueIndex - 1) / math.max(1, #build.queue))
end

------------------------------------------------------------------------
-- Searching
------------------------------------------------------------------------

-- "Mother's Sorrow: 12 of 23 pieces" for sets you can remake at a transmute station
local function AddStickerBook(results, terms)
    local added = 0
    for _, set in ipairs(setNames or {}) do
        local matches = true
        for _, term in ipairs(terms) do
            if not set.search:find(term, 1, true) then
                matches = false
                break
            end
        end
        if matches then
            local unlocked, pieces = GetNumItemSetCollectionSlotsUnlocked(set.id), GetNumItemSetCollectionPieces(set.id)
            if unlocked > 0 and pieces > 0 then
                local pieceId = GetItemSetCollectionPieceInfo(set.id, 1)
                local icon = GetItemLinkIcon(GetItemSetCollectionPieceItemLink(pieceId, LINK_STYLE_DEFAULT, ITEM_TRAIT_TYPE_NONE))
                results[#results + 1] = { name = set.name, icon = icon, kind = "Sticker book", total = 1,
                    places = { { key = "col", name = "Can be remade", note = string.format("%d of %d pieces", unlocked, pieces), count = 1, share = unlocked / math.max(1, pieces) } } }
                added = added + 1
                if added == 3 then return end
            end
        end
    end
end

local ROWS_PER_FRAME = 1500

function WMS.BeginSearch(text)
    local terms = {}
    for term in Normalize(text or ""):gmatch("%S+") do terms[#terms + 1] = term end
    return { rows = rows, position = 0, terms = terms, results = {}, others = {} }
end

-- Looks through the next slice. Returns the finished results, or nil if there is more to do.
function WMS.ContinueSearch(search)
    local terms, results, others = search.terms, search.results, search.others
    local last = math.min(search.position + ROWS_PER_FRAME, #search.rows)
    for index = search.position + 1, last do
        local row = search.rows[index]
        local inWords, inName = true, true
        for _, term in ipairs(terms) do
            if inName and not row.nameKey:find(term, 1, true) then inName = false end
            if not inName and not row.words:find(term, 1, true) then
                inWords = false
                break
            end
        end
        if inWords then
            local target = inName and results or others
            target[#target + 1] = row
        end
    end
    search.position = last
    if last < #search.rows then return nil end

    -- item name matches first, then matches on set, trait, type or place
    for _, row in ipairs(others) do results[#results + 1] = row end
    if #terms > 0 then AddStickerBook(results, terms) end
    return results
end

-- one of your own items, shown while you customize the box
function WMS.GetSample()
    for _, row in ipairs(rows) do
        if row.trait and row.trait ~= "None" then return row end
    end
    return rows[1]
end

function WMS.GetRowName(row)
    if row.total > 1 then
        return string.format("%s (%s)", row.name, ZO_CommaDelimitNumber(row.total))
    end
    return row.name
end

------------------------------------------------------------------------
-- Opening
------------------------------------------------------------------------

function WMS.Open(searchText)
    if not WMS.Blurb then
        CHAT_ROUTER:AddSystemMessage("Where's My Stuff? couldn't start. " .. (WMS.lastError or ""))
        return
    end
    WMS.Blurb:Open(searchText)
end

local function OnSlashCommand(text)
    text = zo_strtrim(text or "")
    if zo_strlower(text) == "reset" then
        for key in pairs(places) do places[key] = nil end
        MarkDirty(BAG_BACKPACK)
        MarkDirty(BAG_WORN)
        MarkDirty(BAG_COMPANION_WORN)
        MarkDirty("house")
        CHAT_ROUTER:AddSystemMessage("Where's My Stuff?: memory cleared. Visit your characters, homes and guild banks to fill it again.")
        return
    end
    -- let the chat box close first
    zo_callLater(function() WMS.Try("Opening", WMS.Open, text) end, 200)
end

------------------------------------------------------------------------
-- Start up
------------------------------------------------------------------------

-- drop deleted characters and guilds you've left
local MAIL_LIFETIME = 30 * 24 * 60 * 60

local function Prune()
    for key, place in pairs(places) do
        if key:sub(1, 2) == "x:" and GetTimeStamp() - place.t > MAIL_LIFETIME then places[key] = nil end
    end
    if RefreshCharacters() > 0 then
        for key in pairs(places) do
            local id = key:match("^[cw]:(.+)$")
            if id and not characterNames[id] then places[key] = nil end
        end
    end
    local guilds, numGuilds = {}, GetNumGuilds()
    for index = 1, numGuilds do guilds[tostring(GetGuildId(index))] = true end
    if numGuilds > 0 then
        for key in pairs(places) do
            local id = key:match("^[gt]:(.+)$")
            if id and not guilds[id] then places[key] = nil end
        end
    end
end

-- a problem in one of these is shown in the box, never as a game error
local function On(event, action)
    EVENT_MANAGER:RegisterForEvent(WMS.name, event, function(...) WMS.Try("Noticing a change", action, ...) end)
end

-- a damaged save file must never stop the add-on: throw away only the broken parts
local function Table(parent, key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end

local function RepairPlaces(saved)
    for key, place in pairs(saved) do
        local isGood = type(key) == "string" and type(place) == "table" and type(place.i) == "table"
        if isGood then
            if type(place.t) ~= "number" then place.t = 0 end
            for packed, count in pairs(place.i) do
                if type(packed) ~= "string" or type(count) ~= "number" then place.i[packed] = nil end
            end
        else
            saved[key] = nil
        end
    end
end

local function OnLoaded(_, addonName)
    if addonName ~= WMS.name then return end
    EVENT_MANAGER:UnregisterForEvent(WMS.name, EVENT_ADD_ON_LOADED)

    local world, account = GetWorldName(), GetDisplayName()
    if type(WheresMyStuff_Data) ~= "table" then WheresMyStuff_Data = { version = 1 } end
    store = Table(Table(WheresMyStuff_Data, world), account)
    places = Table(store, "places")
    RepairPlaces(places)
    currentCharId = GetCurrentCharacterId()

    On(EVENT_INVENTORY_SINGLE_SLOT_UPDATE, function(_, bagId) MarkDirty(bagId) end)
    -- ignore weapon charge and armor wear, which change constantly in fights
    EVENT_MANAGER:AddFilterForEvent(WMS.name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)

    On(EVENT_INVENTORY_FULL_UPDATE, function()
        MarkDirty(BAG_BACKPACK)
        MarkDirty(BAG_WORN)
    end)
    On(EVENT_PLAYER_ACTIVATED, function()
        Prune()
        MarkDirty(BAG_BACKPACK)
        MarkDirty(BAG_WORN)
        MarkDirty(BAG_COMPANION_WORN)
        if InOwnHouse() then MarkDirty("house") end
    end)
    -- logging out or changing zone: save anything still waiting
    On(EVENT_PLAYER_DEACTIVATED, function()
        if dirtyBags[BAG_BACKPACK] or dirtyBags[BAG_WORN] then
            local backpack, worn = ReadBagNow(BAG_BACKPACK), ReadBagNow(BAG_WORN)
            if next(backpack) then SavePlace("c:" .. currentCharId, backpack) end
            if next(worn) then SavePlace("w:" .. currentCharId, worn) end
        end
    end)
    On(EVENT_COMPANION_ACTIVATED, function() MarkDirty(BAG_COMPANION_WORN) end)
    On(EVENT_GUILD_BANK_SELECTED, function() dirtyBags[BAG_GUILDBANK] = nil end)
    On(EVENT_GUILD_BANK_ITEMS_READY, QueueGuildBank)
    On(EVENT_GUILD_BANK_ITEM_ADDED, function() MarkDirty(BAG_GUILDBANK) end)
    On(EVENT_GUILD_BANK_ITEM_REMOVED, function() MarkDirty(BAG_GUILDBANK) end)
    On(EVENT_HOUSING_FURNITURE_PLACED, function() MarkDirty("placed") end)
    On(EVENT_HOUSING_FURNITURE_REMOVED, function() MarkDirty("placed") end)

    On(EVENT_TRADING_HOUSE_RESPONSE_RECEIVED, function(_, responseType, result)
        if responseType == TRADING_HOUSE_RESULT_LISTINGS_PENDING and result == TRADING_HOUSE_RESULT_SUCCESS then QueueStoreListings() end
    end)
    On(EVENT_MAIL_READABLE, function(_, mailId) SaveMail(mailId) end)
    On(EVENT_MAIL_TAKE_ATTACHED_ITEM_SUCCESS, function(_, mailId) ForgetMail(mailId) end)
    On(EVENT_MAIL_REMOVED, function(_, mailId) ForgetMail(mailId) end)

    SLASH_COMMANDS["/wms"] = OnSlashCommand
    SLASH_COMMANDS["/wheresmystuff"] = OnSlashCommand

    -- the new look starts fresh, but the box stays where you put it
    local old = Table(store, "look")
    if old.version ~= 4 then
        store.look = { version = 4, x = old.x, y = old.y, size = old.version == 3 and old.size or nil }
    end
    -- one full list: show as much as fits
    if not store.look.fullList then
        store.look.fullList, store.look.results, store.look.spots, store.look.showTabs = true, nil, nil, nil
    end
    if WMS.Try("Making the box", WMS.InitializeBlurb, store.look) then
        WMS.Try("Settings", WMS.RegisterSettings)
    end
end

EVENT_MANAGER:RegisterForEvent(WMS.name, EVENT_ADD_ON_LOADED, OnLoaded)
