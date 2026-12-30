-- The inventory window: its list of every item, grouped, built from the saved data. See Browser.lua.

local FIL = FurysInventoryLedger
local I = FIL.browserInner

-- What each item is (cached per link)
-- The game's own inventory tabs, in the game's order. All first.
local TYPES = {
    ITEM_TYPE_DISPLAY_CATEGORY_ALL,
    ITEM_TYPE_DISPLAY_CATEGORY_WEAPONS,
    ITEM_TYPE_DISPLAY_CATEGORY_ARMOR,
    ITEM_TYPE_DISPLAY_CATEGORY_JEWELRY,
    ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE,
    ITEM_TYPE_DISPLAY_CATEGORY_CRAFTING,
    ITEM_TYPE_DISPLAY_CATEGORY_FURNISHING,
    ITEM_TYPE_DISPLAY_CATEGORY_COMPANION,
    ITEM_TYPE_DISPLAY_CATEGORY_MISCELLANEOUS,
}

-- Checked in this order; the first that fits is the item's type. Misc catches the rest.
local CHECK_ORDER = {
    ITEM_TYPE_DISPLAY_CATEGORY_WEAPONS,
    ITEM_TYPE_DISPLAY_CATEGORY_ARMOR,
    ITEM_TYPE_DISPLAY_CATEGORY_JEWELRY,
    ITEM_TYPE_DISPLAY_CATEGORY_CONSUMABLE,
    ITEM_TYPE_DISPLAY_CATEGORY_CRAFTING,
    ITEM_TYPE_DISPLAY_CATEGORY_FURNISHING,
}

local infoCache = {}

local function LinkCategory(link)
    if GetItemLinkActorCategory(link) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
        return ITEM_TYPE_DISPLAY_CATEGORY_COMPANION
    end
    for _, cat in ipairs(CHECK_ORDER) do
        if ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory(link, cat) then return cat end
    end
    return ITEM_TYPE_DISPLAY_CATEGORY_MISCELLANEOUS
end

local function ItemInfo(link)
    local info = infoCache[link]
    if info then return info end
    info = {}
    if link:find(":collectible:", 1, true) then
        local id = GetCollectibleIdFromLink(link)
        info.name = zo_strformat(SI_TOOLTIP_ITEM_NAME, GetCollectibleName(id))
        info.icon = GetCollectibleIcon(id)
        info.cat = ITEM_TYPE_DISPLAY_CATEGORY_FURNISHING
        info.quality = ITEM_DISPLAY_QUALITY_NORMAL
        info.key = "c" .. tostring(id)
    else
        local base = FIL.LinkBase(link)   -- name, set, quality number (cached there too)
        info.name = base.name or ""
        info.set = base.set or ""
        info.quality = base.qnum or ITEM_DISPLAY_QUALITY_NORMAL
        info.icon = GetItemLinkInfo(link)
        info.equip = GetItemLinkEquipType(link)
        info.armor = GetItemLinkArmorType(link)
        info.trait = GetItemLinkTraitInfo(link)
        -- Companion gear has its own trait numbers with the same names, so the picker lists and
        -- matches traits by name (each name once)
        if info.trait and info.trait ~= ITEM_TRAIT_TYPE_NONE then
            info.traitName = GetString("SI_ITEMTRAITTYPE", info.trait)
        end
        info.cat = LinkCategory(link)
        -- One row per item, kept apart only where it matters: gear by quality, trait and level.
        local id = GetItemLinkItemId(link)
        if info.equip ~= EQUIP_TYPE_INVALID then
            info.key = table.concat({ id, info.quality, info.trait or 0, GetItemLinkRequiredChampionPoints(link),
                GetItemLinkRequiredLevel(link) }, ":")
        else
            info.key = tostring(id)
        end
    end
    info.lowName = zo_strlower(info.name)
    info.lowSet = zo_strlower(info.set or "")
    infoCache[link] = info
    return info
end

-- The data: every item on every account, one entry per item, with each place it sits in
local function ShortAccount(acctKey)
    return acctKey:match("^(%S+)") or acctKey
end

-- The list is built one container at a time, so it can be made in small steps after the window opens
-- (see "Refreshing in steps" below) as well as all at once. And a container one item at a time
-- (AddOne), so a step is one item.
local function ContainerPlace(cont, acctKey)
    local kind = FIL.PlaceKind(cont)
    if not kind then return nil end
    -- a guild bank is the same on every account, so it carries no @name
    local label = (kind == "guildbank" and "" or FIL.AccountPrefix(acctKey)) .. FIL.PlaceLabel(cont)
    return { kind = kind, label = label, acct = acctKey }
end

-- Adds one item of a container to a build { byKey, out, traits }.
local function AddOne(b, place, it)
    local info
    if it.l then
        info = ItemInfo(it.l)
    elseif it.n and not it.cur then
        -- placed furniture with no link: its name only
        info = infoCache["name:" .. it.n]
        if not info then
            info = { name = it.n, lowName = zo_strlower(it.n), lowSet = "", key = "n" .. it.n,
                     cat = ITEM_TYPE_DISPLAY_CATEGORY_FURNISHING, quality = ITEM_DISPLAY_QUALITY_NORMAL }
            infoCache["name:" .. it.n] = info
        end
    end
    if not info then return end
    local entry = b.byKey[info.key]
    if not entry then
        entry = { info = info, link = it.l, places = {}, byLabel = {} }
        b.byKey[info.key] = entry
        b.out[#b.out + 1] = entry
    end
    local label = place.label
    local p = entry.byLabel[label]
    if not p then
        p = { label = label, kind = place.kind, acct = place.acct, qty = 0 }
        entry.byLabel[label] = p
        entry.places[#entry.places + 1] = p
    end
    p.qty = p.qty + it.q
    -- How many of them could be sold (market value): not bound, not stolen, not a guild bank's
    if place.kind ~= "guildbank" and FIL.Price.Sellable(it) then p.sell = (p.sell or 0) + it.q end
    if info.traitName and info.traitName ~= "" then b.traits[info.traitName] = true end
end

-- Adds one whole container to a build.
local function AddContainer(b, cont, acctKey)
    local place = ContainerPlace(cont, acctKey)
    if not place then return end
    for _, it in ipairs(FIL.Items(cont)) do AddOne(b, place, it) end
end

-- Puts the items in name order. Only the names are sorted, by the game itself, and each name brings
-- its items along: that is far fewer steps than comparing the items two by two.
local function SortByName(list)
    local names, byName = {}, {}
    for _, entry in ipairs(list) do
        local low = entry.info.lowName
        local same = byName[low]
        if same then
            same[#same + 1] = entry
        else
            byName[low] = { entry }
            names[#names + 1] = low
        end
    end
    table.sort(names)
    local at = 0
    for _, low in ipairs(names) do
        for _, entry in ipairs(byName[low]) do
            at = at + 1
            list[at] = entry
        end
    end
end

-- The last step of a build: each item's places, most first, and the items in name order (the
-- window's usual order, so showing them by name needs no sorting of the whole list again).
local function MostFirst(x, y)
    if x.qty ~= y.qty then return x.qty > y.qty end
    return x.label < y.label
end

local function FinishBuild(b)
    for _, entry in ipairs(b.out) do
        table.sort(entry.places, MostFirst)
    end
    SortByName(b.out)
    I.traitsSeen = b.traits
    return b.out
end

local function NewBuild()
    return { byKey = {}, out = {}, traits = {} }
end

local function BuildEntries()
    local b = NewBuild()
    FIL.EachContainer(function(cont, acctKey) AddContainer(b, cont, acctKey) end, true, FIL.GuildBanksOn())
    return FinishBuild(b)
end

local function Entries()
    if FIL.HasPending() then FIL.FlushPending() end
    if not I.entries or I.entriesRev ~= FIL.dataRev then
        I.entries = BuildEntries()
        I.entriesRev = FIL.dataRev
    end
    return I.entries
end

I.TYPES, I.ShortAccount, I.ContainerPlace, I.AddOne, I.SortByName = TYPES, ShortAccount, ContainerPlace, AddOne, SortByName
I.MostFirst, I.NewBuild, I.Entries = MostFirst, NewBuild, Entries
