-- What you wear and slot, read once for every Fury addon. What each function gives: CODE-NOTES.md.
-- Rule for this file: only add.

local Loadout = {}
LibFury.Loadout = Loadout
local Text = LibFury.Text

local ENGLISH = LibFury.LANG == "en"
local BARS = { HOTBAR_CATEGORY_PRIMARY, HOTBAR_CATEGORY_BACKUP }
local WORN = {
    EQUIP_SLOT_HEAD, EQUIP_SLOT_SHOULDERS, EQUIP_SLOT_CHEST, EQUIP_SLOT_HAND, EQUIP_SLOT_WAIST,
    EQUIP_SLOT_LEGS, EQUIP_SLOT_FEET, EQUIP_SLOT_NECK, EQUIP_SLOT_RING1, EQUIP_SLOT_RING2,
    EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF,
}
local WEAPONS = {
    [HOTBAR_CATEGORY_PRIMARY] = { EQUIP_SLOT_MAIN_HAND, EQUIP_SLOT_OFF_HAND, poison = EQUIP_SLOT_POISON },
    [HOTBAR_CATEGORY_BACKUP] = { EQUIP_SLOT_BACKUP_MAIN, EQUIP_SLOT_BACKUP_OFF, poison = EQUIP_SLOT_BACKUP_POISON },
}
local ONE_BAR = {
    [EQUIP_SLOT_MAIN_HAND] = "front", [EQUIP_SLOT_OFF_HAND] = "front",
    [EQUIP_SLOT_BACKUP_MAIN] = "back", [EQUIP_SLOT_BACKUP_OFF] = "back",
}
Loadout.BARS, Loadout.WORN = BARS, WORN

-- The ability on a slot, or 0 (a scribed skill gives its real ability).
function Loadout.Slot(slot, bar)
    local kind, id = GetSlotType(slot, bar), GetSlotBoundId(slot, bar)
    if kind == ACTION_TYPE_CRAFTED_ABILITY then return GetAbilityIdForCraftedAbilityId(id) end
    return kind == ACTION_TYPE_ABILITY and id or 0
end

-- Calls fn(id, slot, bar) for each slotted ability, front bar first.
function Loadout.EachSkill(fn)
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do
            local id = Loadout.Slot(slot, bar)
            if id > 0 then fn(id, slot, bar) end
        end
    end
end

-- A text that is new when your bars, worn gear, weapon enchants or skill points changed. It takes some 60 game
-- calls and the boxes ask for it with every redraw, so in combat one answer is good for a second
-- (fresh = read it now).
local FIGHT_MS = 1000
local parts, lastKey, lastAt = {}, nil, 0
function Loadout.Key(fresh)
    local n, now = 0, GetFrameTimeMilliseconds()
    if lastKey and not fresh and now - lastAt < FIGHT_MS and IsUnitInCombat("player") then return lastKey end
    local function Add(value)
        n = n + 1
        parts[n] = value
    end
    for _, bar in ipairs(BARS) do
        for slot = LibFury.FIRST_SKILL_SLOT, LibFury.ULT_SLOT do Add(Loadout.Slot(slot, bar)) end
        Add(GetItemId(BAG_WORN, WEAPONS[bar].poison))
        for _, slot in ipairs(WEAPONS[bar]) do Add(GetItemLinkFinalEnchantId(GetItemLink(BAG_WORN, slot))) end
    end
    for _, slot in ipairs(WORN) do Add(GetItemId(BAG_WORN, slot)) end
    Add(GetAvailableSkillPoints())
    lastKey, lastAt = table.concat(parts, ",", 1, n), now
    return lastKey
end

-- A function that gives what read() returned, and reads again only when Key() is new.
function Loadout.Cached(read)
    local kept, keptKey
    return function()
        local key = Loadout.Key()
        if not kept or key ~= keptKey then kept, keptKey = read(), key end
        return kept
    end
end

-- Worn sets
local function AddPiece(found, list, slot)
    local link = GetItemLink(BAG_WORN, slot)
    if link == "" then return end
    local hasSet, setName, bonuses, _, max, setId = GetItemLinkSetInfo(link, true)
    if not hasSet then return end
    local plainId = GetItemSetUnperfectedSetId(setId)
    local perfected = plainId > 0
    local id = perfected and plainId or setId
    local set = found[id]
    if not set then
        local name = setName
        if perfected then name = GetItemSetName(plainId) end
        set = { id = id, name = Text.Clean(name), names = {}, link = link, max = max, bonusCount = bonuses, bonuses = {},
            all = { body = 0, front = 0, back = 0 }, perfected = { body = 0, front = 0, back = 0 } }
        set.names[set.name] = true
        found[id] = set
        list[#list + 1] = set
    end
    set.names[Text.Clean(setName)] = true
    local part = ONE_BAR[slot] or "body"
    local pieces = GetItemLinkEquipType(link) == EQUIP_TYPE_TWO_HAND and 2 or 1
    set.all[part] = set.all[part] + pieces
    if perfected then set.perfected[part] = set.perfected[part] + pieces end
end

local function BestBar(count) return count.body + math.max(count.front, count.back) end

local function NamesSeconds(low)
    for _, word in ipairs(Text.Words(SI_LIBFURY_BOX_MATCH_SECONDS)) do
        if string.find(low, "%d%s*" .. word) then return true end
    end
    return false
end

-- The seconds in "This effect can occur once every 10 seconds", or nil.
local function OnceEvery(low)
    for _, word in ipairs(Text.Words(SI_LIBFURY_MATCH_ONCE_EVERY)) do
        local seconds = string.match(low, word .. "%D?%D?(%d+[%.,]?%d*)")
        if seconds then return tonumber((string.gsub(seconds, ",", "."))) end
    end
    return nil
end

local function ReadBonus(set, index)
    local need, text, perfected = GetItemLinkSetBonusInfo(set.link, true, index)
    if not (need and text) then return end
    local plain = Text.Plain(text)
    local low = zo_strlower(plain)
    local bonus = { need = need, text = plain, low = low, perfected = perfected == true,
        active = (perfected and BestBar(set.perfected) or set.worn) >= need,
        every = OnceEvery(low),
        lasts = tonumber(string.match(low, "for (%d+%.?%d*) second")) }
    set.bonuses[#set.bonuses + 1] = bonus
    if not bonus.active then return end
    set.active = true
    set.cd = set.cd or bonus.every
    if bonus.every or (not ENGLISH and NamesSeconds(low)) then set.timed = true end
end

Loadout.Sets = Loadout.Cached(function()
    local found, list = {}, {}
    for _, slot in ipairs(WORN) do AddPiece(found, list, slot) end
    for _, set in ipairs(list) do
        set.worn = BestBar(set.all)
        set.least = set.all.body + math.min(set.all.front, set.all.back)
        for index = 1, set.bonusCount do ReadBonus(set, index) end
    end
    return list
end)

-- Your worn weapons, front bar first: { bar, slot, link, enchant, poison }.
function Loadout.Weapons()
    local list = {}
    for _, bar in ipairs(BARS) do
        local poison = GetItemLink(BAG_WORN, WEAPONS[bar].poison) ~= ""
        for _, slot in ipairs(WEAPONS[bar]) do
            local link = GetItemLink(BAG_WORN, slot)
            if link ~= "" then
                local _, enchant = GetItemLinkEnchantInfo(link)
                list[#list + 1] = { bar = bar, slot = slot, link = link, poison = poison,
                    enchant = zo_strformat("<<1>>", enchant or "") }
            end
        end
    end
    return list
end

-- How many worn pieces are below their best: { total, notGold, under, noEnchant, noTrait }.
function Loadout.GearCounts()
    local cap = GetChampionPointsPlayerProgressionCap()
    local capped = GetPlayerChampionPointsEarned() >= cap
    local n = { total = 0, notGold = 0, under = 0, noEnchant = 0, noTrait = 0 }
    local function Count(key, bad) if bad then n[key] = n[key] + 1 end end
    for _, slot in ipairs(WORN) do
        local link = GetItemLink(BAG_WORN, slot)
        if link ~= "" then
            local _, enchant = GetItemLinkEnchantInfo(link)
            Count("total", true)
            Count("notGold", GetItemLinkFunctionalQuality(link) < ITEM_FUNCTIONAL_QUALITY_LEGENDARY)
            Count("under", capped and GetItemLinkRequiredChampionPoints(link) < cap)
            Count("noEnchant", not enchant or enchant == "")
            Count("noTrait", GetItemLinkTraitInfo(link) == ITEM_TRAIT_TYPE_NONE)
        end
    end
    return n
end

-- Your champion bar: a list of stars { id, name, tree } (id 0 = empty slot) and a list of its trees
-- { name, world, slots, filled, stars }. world = the Craft tree.
function Loadout.Stars()
    local stars, trees, byId = {}, {}, {}
    local first, last = GetAssignableChampionBarStartAndEndSlots()
    for slot = first, last do
        local treeId = GetRequiredChampionDisciplineIdForSlot(slot, HOTBAR_CATEGORY_CHAMPION)
        local tree = byId[treeId]
        if not tree then
            tree = { name = "?", world = false, slots = 0, filled = 0, stars = {} }
            if treeId > 0 then
                tree.name = zo_strformat(SI_CHAMPION_CONSTELLATION_NAME_FORMAT, GetChampionDisciplineName(treeId))
                tree.world = GetChampionDisciplineType(treeId) == CHAMPION_DISCIPLINE_TYPE_WORLD
            end
            byId[treeId] = tree
            trees[#trees + 1] = tree
        end
        local star = { id = GetSlotBoundId(slot, HOTBAR_CATEGORY_CHAMPION), tree = tree }
        tree.slots = tree.slots + 1
        if star.id > 0 then
            star.name = zo_strformat(SI_CHAMPION_STAR_NAME, GetChampionSkillName(star.id))
            tree.filled = tree.filled + 1
        end
        tree.stars[#tree.stars + 1] = star
        stars[#stars + 1] = star
    end
    return stars, trees
end

-- Your mundus boons: a list of names and a list of their ability ids.
function Loadout.Mundus()
    local names, ids = {}, {}
    for _, index in ipairs({ GetUnitActiveMundusStoneBuffIndices("player") }) do
        local name, _, _, _, _, _, _, _, _, _, id = GetUnitBuffInfo("player", index)
        names[#names + 1] = zo_strformat(SI_ABILITY_NAME, name)
        ids[#ids + 1] = id
    end
    return names, ids
end
