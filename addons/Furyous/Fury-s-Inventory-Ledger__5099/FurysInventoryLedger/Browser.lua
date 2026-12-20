-- Fury's Inventory Ledger - the inventory window (2026.12.08.04)
-- Every item you own on every account, in a window that sits beside the bag, the bank, the guild
-- bank and house storage, or opens on its own (/ledger window or a key you bind). Filters: account,
-- place, item type, slot, weight, quality and trait, each with several picks at once (any of the
-- picks in one filter, all of the filters together), plus the Find box.
--
-- Modeled on Inventory Insight by manavortex, AssemblerManiac and Sharlikran. Inventory Insight is
-- a perfect addon, only lacking the multi-account support Albert needed; this window was recreated
-- only for that support. All code here is our own.
--
-- It only reads the saved containers (FIL.EachContainer, FIL.Items) and never changes them. Off
-- means off: nothing here is built and no event or scene is touched until the window is first
-- opened or one of its "show beside" switches is turned on.

local FIL = FurysInventoryLedger

FIL.BROWSER_SCENE = "FurysInventoryLedgerBrowser"

local ROW_HEIGHT = 46
local WHERE_MAX  = 4         -- places named on a row's second line before "+N more"
local DOCK_GAP   = 30        -- space between the window and the game's bag panel
local REFRESH_MS = 400       -- after an item moves while the window is open

-- The game screens it can sit beside, and the settings key for each.
local DOCK_SCENES = {
    { key = "bag",       scene = "inventory" },
    { key = "bank",      scene = "bank" },
    { key = "guildBank", scene = "guildBank" },
    { key = "houseBank", scene = "houseBank" },
}

local built = false
local open = false   -- 2026.12.08.06: true from the moment the window starts to show (the game unhides it a moment later)
local win, list
local fragment
local drops = {}             -- filter name -> drop-down button (2026.12.11.01: LibFury drop-downs)
local picks = {}             -- filter name -> 0 (everything) or { [value] = true }; remembered
local choicesOf = {}         -- filter name -> { { id =, label = }, ... }, the "all" line first
local PICKERS = {
    Account = { all = GetString(FURYSINVENTORYLEDGER_ALL_ACCOUNTS), width = 210, tip = GetString(FURYSINVENTORYLEDGER_ACCOUNTS_NONE_TICKED_SHOWS_EVERY_ACCOUNT) },
    Place = { all = GetString(FURYSINVENTORYLEDGER_ALL_PLACES), tip = GetString(FURYSINVENTORYLEDGER_PLACES_NONE_TICKED_SHOWS_EVERYWHERE) },
    Slot = { all = GetString(FURYSINVENTORYLEDGER_ANY_SLOT), width = 127, tip = GetString(FURYSINVENTORYLEDGER_WHERE_THE_GEAR_IS_WORN) },
    Weight = { all = GetString(FURYSINVENTORYLEDGER_ANY_WEIGHT), width = 127, tip = GetString(FURYSINVENTORYLEDGER_ARMOR_WEIGHT) },
    Quality = { all = GetString(FURYSINVENTORYLEDGER_ANY_QUALITY), width = 127, tip = GetString(FURYSINVENTORYLEDGER_QUALITY) },
    Trait = { all = GetString(FURYSINVENTORYLEDGER_ANY_TRAIT), width = 127, tip = GetString(FURYSINVENTORYLEDGER_TRAIT_ONLY_TRAITS_YOU_OWN_ARE) },
}
local typeButtons = {}       -- display category -> button
local pickedTypes = {}       -- display category -> true; empty = every type
local sortKey, sortUp = "name", true
local entries, entriesRev    -- every item, grouped, built from the saved data
local traitsSeen             -- trait name -> true, for the Trait picker (2026.12.08.13: by name)
local accountsKey            -- the accounts the Account picker was filled with
local traitsKey              -- the traits the Trait picker was filled with
local listening = false

------------------------------------------------------------------------------
-- What each item is (cached per link)
------------------------------------------------------------------------------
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
        local base = FIL.LinkInfo(link)   -- name, set, quality number (cached there too)
        info.name = base.name or ""
        info.set = base.set or ""
        info.quality = base.qnum or ITEM_DISPLAY_QUALITY_NORMAL
        info.icon = GetItemLinkInfo(link)
        info.equip = GetItemLinkEquipType(link)
        info.armor = GetItemLinkArmorType(link)
        info.trait = GetItemLinkTraitInfo(link)
        -- 2026.12.08.13: companion gear has its own trait numbers with the same names, so the
        -- picker lists and matches traits by name (each name once)
        if info.trait and info.trait ~= ITEM_TRAIT_TYPE_NONE then
            info.traitName = GetString("SI_ITEMTRAITTYPE", info.trait)
        end
        if GetItemLinkActorCategory(link) == GAMEPLAY_ACTOR_CATEGORY_COMPANION then
            info.cat = ITEM_TYPE_DISPLAY_CATEGORY_COMPANION
        else
            info.cat = ITEM_TYPE_DISPLAY_CATEGORY_MISCELLANEOUS
            for _, cat in ipairs(CHECK_ORDER) do
                if ZO_ItemFilterUtils.IsItemLinkFilterDataInItemTypeDisplayCategory(link, cat) then
                    info.cat = cat
                    break
                end
            end
        end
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

------------------------------------------------------------------------------
-- The data: every item on every account, one entry per item, with each place it sits in
------------------------------------------------------------------------------
local function ShortAccount(acctKey)
    return acctKey:match("^(%S+)") or acctKey
end

-- 2026.12.12.01: the list is built one container at a time, so it can be made in small steps
-- after the window opens (see "Refreshing in steps" below) as well as all at once.
-- 2026.12.13.12: and a container one item at a time (AddOne), so a step is one item.
-- What a container adds to every one of its items: { kind, label, acct }. nil for a container
-- the window does not show.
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
    -- 2026.12.16.01: how many of them could be sold (market value): not bound, not stolen, not a guild bank's
    if place.kind ~= "guildbank" and FIL.Price.Sellable(it) then p.sell = (p.sell or 0) + it.q end
    if info.traitName and info.traitName ~= "" then b.traits[info.traitName] = true end
end

-- Adds one whole container to a build.
local function AddContainer(b, cont, acctKey)
    local place = ContainerPlace(cont, acctKey)
    if not place then return end
    for _, it in ipairs(FIL.Items(cont)) do AddOne(b, place, it) end
end

local function ByLowName(a, b) return a.info.lowName < b.info.lowName end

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
    table.sort(b.out, ByLowName)
    traitsSeen = b.traits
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
    if not entries or entriesRev ~= FIL.dataRev then
        entries = BuildEntries()
        entriesRev = FIL.dataRev
    end
    return entries
end

------------------------------------------------------------------------------
-- Multi-select pickers (the game's own dropdown, with several picks)
------------------------------------------------------------------------------
local function Picked(name)
    local value = picks[name]
    if type(value) == "table" and next(value) then return value end
    return nil
end

local function PickedNames(name)
    local names, value = {}, picks[name]
    if type(value) ~= "table" then return names end
    for _, c in ipairs(choicesOf[name] or {}) do
        if value[c.id] then names[#names + 1] = c.label end
    end
    return names
end

-- Draws a picker's button: what is ticked, or "3 picked" when the names do not fit.
local function PaintPicker(name)
    local T, button, def = FIL.Theme, drops[name], PICKERS[name]
    if not button or not choicesOf[name] then return end
    T.SetDrop(button, { choices = choicesOf[name], value = picks[name], multi = true, allId = 0, tip = def.tip,
        onPick = function(value)
            picks[name] = value
            PaintPicker(name)
            FIL.RefreshBrowser()
        end })
    picks[name] = button.furyDrop.value
    local room = def.width or button:GetWidth()
    local names = PickedNames(name)
    if #names > 1 and room > 0 and button:GetLabelControl():GetTextWidth() + 16 > room then
        button:SetText(string.format(GetString(FURYSINVENTORYLEDGER_PICKED), #names) .. T.ARROW)
    end
    if def.width then button:SetWidth(def.width) end
end

-- Fills a picker with { name, value } choices. Ticks whose value is still offered stay.
local function Fill(name, choices)
    local offered = { { id = 0, label = PICKERS[name].all } }
    for _, choice in ipairs(choices) do offered[#offered + 1] = { id = choice.value, label = choice.name } end
    choicesOf[name] = offered
    PaintPicker(name)
end

local function MakePicker(name)
    local T = FIL.Theme
    local button = win:GetNamedChild(name)
    T.SkinButton(button)
    button:SetHandler("OnClicked", function(self)
        local d = self.furyDrop
        if d then
            T.HideTip()
            T.ShowChoices(self, d.choices, d.value, d.onPick, d)
        end
    end)
    T.Tip(button, function() return PICKERS[name].tip .. "\n" .. T.MULTI_HINT end)
    drops[name] = button
    return button
end

local function EnumChoices(prefix, values)
    local out = {}
    for _, v in ipairs(values) do out[#out + 1] = { name = GetString(prefix, v), value = v } end
    return out
end

-- Quality names with the color the game draws them in, in words, so color is never the only sign.
-- 2026.12.13.06: each quality's pick id is its number plus one. Gray (Worn) is number 0, the same
-- id as "Any quality", so it could not be unticked and always showed as picked.
local QUALITY_ID = 1

local QUALITY_WORD = {
    [ITEM_DISPLAY_QUALITY_TRASH] = "gray", [ITEM_DISPLAY_QUALITY_NORMAL] = "white",
    [ITEM_DISPLAY_QUALITY_MAGIC] = "green", [ITEM_DISPLAY_QUALITY_ARCANE] = "blue",
    [ITEM_DISPLAY_QUALITY_ARTIFACT] = "purple", [ITEM_DISPLAY_QUALITY_LEGENDARY] = "gold",
    [ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE] = "orange",
}

local PLACE_CHOICES = {
    { name = GetString(FURYSINVENTORYLEDGER_BAGS), value = "bag" },
    { name = GetString(FURYSINVENTORYLEDGER_WORN), value = "worn" },
    { name = GetString(FURYSINVENTORYLEDGER_COMPANIONS), value = "companion" },
    { name = GetString(FURYSINVENTORYLEDGER_BANK), value = "bank" },
    { name = GetString(FURYSINVENTORYLEDGER_CRAFT_BAG), value = "craft" },
    { name = GetString(FURYSINVENTORYLEDGER_HOUSE_STORAGE), value = "storage" },
    { name = GetString(FURYSINVENTORYLEDGER_FURNITURE_VAULT), value = "vault" },
    { name = GetString(FURYSINVENTORYLEDGER_PLACED_IN_HOUSES), value = "placed" },
}
local GUILD_CHOICE = { name = GetString(FURYSINVENTORYLEDGER_GUILD_BANKS), value = "guildbank" }   -- 2026.12.08.14, with Read guild banks on
local placeWithGuild                                                  -- what the Place picker was filled with

local function FillPlaces()
    local on = FIL.GuildBanksOn()
    if on == placeWithGuild then return end
    placeWithGuild = on
    local choices = {}
    for _, c in ipairs(PLACE_CHOICES) do choices[#choices + 1] = c end
    if on then choices[#choices + 1] = GUILD_CHOICE end
    table.sort(choices, function(a, b) return a.name < b.name end)   -- 2026.12.11.01: A to Z
    Fill("Place", choices)
end

local SLOTS = {
    EQUIP_TYPE_HEAD, EQUIP_TYPE_SHOULDERS, EQUIP_TYPE_CHEST, EQUIP_TYPE_HAND, EQUIP_TYPE_WAIST,
    EQUIP_TYPE_LEGS, EQUIP_TYPE_FEET, EQUIP_TYPE_NECK, EQUIP_TYPE_RING,
    EQUIP_TYPE_ONE_HAND, EQUIP_TYPE_TWO_HAND, EQUIP_TYPE_MAIN_HAND, EQUIP_TYPE_OFF_HAND,
}

local function FillAccounts()
    local keys = {}
    for acctKey in pairs(FIL.GetAllAccounts()) do
        if not FIL.Theme.HiddenAccount(acctKey) then keys[#keys + 1] = acctKey end
    end
    -- 2026.12.08.12: A to Z by the @name alone, capitals or not, numbers in number order (2 before 10).
    -- The game compares text ignoring spaces and brackets, so "@Furyous (NA Megaserver)" came after
    -- "@Furyous02 (NA...)" when the server name was part of the compare. Same name: by server.
    local function SortKey(k)
        return (zo_strlower(ShortAccount(k)):gsub("%d+", function(d) return string.format("%08d", tonumber(d)) end))
    end
    table.sort(keys, function(a, b)
        local ka, kb = SortKey(a), SortKey(b)
        if ka == kb then return a < b end
        return ka < kb
    end)
    local joined = table.concat(keys, "\1")
    if joined == accountsKey then return end
    accountsKey = joined
    local choices = {}
    for _, k in ipairs(keys) do choices[#choices + 1] = { name = ShortAccount(k), value = k } end
    Fill("Account", choices)
end

local function FillTraits()
    local choices, names = {}, {}
    for name in pairs(traitsSeen or {}) do choices[#choices + 1] = { name = name, value = name } end
    table.sort(choices, function(a, b) return a.name < b.name end)
    -- 2026.12.08.16: refill only when the traits changed; refilling closed the open list after each pick
    for i, c in ipairs(choices) do names[i] = c.name end
    local joined = table.concat(names, "\1")
    if joined == traitsKey then return end
    traitsKey = joined
    Fill("Trait", choices)
end

------------------------------------------------------------------------------
-- Item type buttons: a click picks one type, Ctrl+click adds or takes away more
------------------------------------------------------------------------------
local function PaintTypes()
    local none = next(pickedTypes) == nil
    for cat, button in pairs(typeButtons) do
        local on = (cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL and none) or pickedTypes[cat]
        local icons = button.icons
        button:SetNormalTexture(on and icons.down or icons.up)
        button.light:SetHidden(not on)
    end
end

local function OnTypeClicked(cat)
    if cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL then
        pickedTypes = {}
    elseif IsControlKeyDown() then
        pickedTypes[cat] = (not pickedTypes[cat]) or nil
    else
        local only = pickedTypes[cat] and next(pickedTypes, next(pickedTypes)) == nil
        pickedTypes = only and {} or { [cat] = true }
    end
    PaintTypes()
    FIL.RefreshBrowser()
end

local function MakeTypeButtons()
    local holder = win:GetNamedChild("Types")
    local T = FIL.Theme
    local prev
    for _, cat in ipairs(TYPES) do
        local icons = ZO_ItemFilterUtils.GetItemTypeDisplayCategoryFilterIcons(cat)
        local b = WINDOW_MANAGER:CreateControl(holder:GetName() .. "Type" .. cat, holder, CT_BUTTON)
        b:SetDimensions(40, 40)
        if prev then b:SetAnchor(LEFT, prev, RIGHT, 4, 0) else b:SetAnchor(LEFT, holder, LEFT, 0, 0) end
        b:SetNormalTexture(icons.up)
        b:SetPressedTexture(icons.down)
        b:SetMouseOverTexture(icons.over)
        b.icons = icons
        -- A soft violet light behind a picked type, so it shows by more than the icon's own color.
        local light = T.Rect(b:GetName() .. "Light", b, T.VIOLET, DL_BACKGROUND, 3)
        light:SetAnchor(TOPLEFT, b, TOPLEFT, -2, -2)
        light:SetAnchor(BOTTOMRIGHT, b, BOTTOMRIGHT, 2, 2)
        light:SetAlpha(0.35)
        b.light = light
        b:SetHandler("OnClicked", function() OnTypeClicked(cat) end)
        local name = GetString("SI_ITEMTYPEDISPLAYCATEGORY", cat)
        T.Tip(b, cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL and (GetString(FURYSINVENTORYLEDGER_ALL_TYPES)) or
            { title = name, text = GetString(FURYSINVENTORYLEDGER_CLICK_SHOW_ONLY) .. name .. GetString(FURYSINVENTORYLEDGER_CTRL_CLICK_ADD_IT_TO_THE) })
        typeButtons[cat] = b
        prev = b
    end
    local hint = WINDOW_MANAGER:CreateControl(holder:GetName() .. "Hint", holder, CT_LABEL)
    hint:SetFont(FIL.Theme.Font("$(ANTIQUE_FONT)|14|soft-shadow-thin"))
    T.Paint(hint, T.MUTED)
    hint:SetAnchor(LEFT, prev, RIGHT, 10, 0)
    hint:SetText(GetString(FURYSINVENTORYLEDGER_CLICK_ONE_TYPE_CTRL_CLICK_ADD))
end

------------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------------
local function WhereText(places)
    local parts = {}
    for i, p in ipairs(places) do
        if i > WHERE_MAX then
            parts[#parts + 1] = zo_strformat(GetString(FURYSINVENTORYLEDGER_MORE), #places - WHERE_MAX)
            break
        end
        parts[#parts + 1] = p.label .. " " .. ZO_CommaDelimitNumber(p.qty)
    end
    return table.concat(parts, ",  ")
end

local function SetupRow(row, data)
    local info = data.entry.info
    row:GetNamedChild("Icon"):SetTexture(info.icon or "")
    local name = row:GetNamedChild("Name")
    name:SetText(info.name)
    name:SetColor(GetItemQualityColor(info.quality or ITEM_DISPLAY_QUALITY_NORMAL):UnpackRGBA())
    -- 2026.12.08.21: the "where" text is made the first time a row is on screen, not for every item at open
    if not data.where then data.where = WhereText(data.places) end
    row:GetNamedChild("Where"):SetText(data.where)
    row:GetNamedChild("Count"):SetText(ZO_CommaDelimitNumber(data.qty))
    -- 2026.12.16.01: market value (blank when none of them can be sold: bound, stolen or a guild bank's)
    local worth = row:GetNamedChild("Worth")
    local T = FIL.Theme
    if data.worth == nil then
        worth:SetText(data.sell > 0 and "..." or "")
        worth:SetColor(T.MUTED:UnpackRGBA())
    elseif data.worth == false then
        worth:SetText(GetString(FURYSINVENTORYLEDGER_NO_PRICE))
        worth:SetColor(T.WARN:UnpackRGBA())
    else
        worth:SetText(ZO_CommaDelimitNumber(data.worth))
        worth:SetColor(T.TEXT:UnpackRGBA())
    end
    row.data = data
end

------------------------------------------------------------------------------
-- 2026.12.16.01: the Worth column and line (Inventory Ledger settings > Market value)
------------------------------------------------------------------------------
local rowControls = {}    -- the rows on screen, top to bottom (2026.12.16.02: declared above LayOutWorth, which uses it)
local worthLaidOut = false   -- the rows and headings are placed for the Worth column

local function WorthWanted()
    local P = FIL.Price
    return P.On() and P.Source() ~= nil and not FIL.GetSettings().marketNoColumn
end

-- Places a row's labels with or without the Worth column.
local function LayOutRow(row, on)
    local count, worth = row:GetNamedChild("Count"), row:GetNamedChild("Worth")
    local name, where = row:GetNamedChild("Name"), row:GetNamedChild("Where")
    local right = on and -194 or -84
    count:ClearAnchors()
    count:SetAnchor(RIGHT, row, RIGHT, on and -116 or -8, 0)
    worth:SetHidden(not on)
    name:ClearAnchors()
    name:SetAnchor(TOPLEFT, row, TOPLEFT, 48, 2)
    name:SetAnchor(TOPRIGHT, row, TOPRIGHT, right, 2)
    where:ClearAnchors()
    where:SetAnchor(TOPLEFT, row, TOPLEFT, 48, 25)
    where:SetAnchor(TOPRIGHT, row, TOPRIGHT, right, 25)
end

local function LayOutWorth(on)
    if worthLaidOut == on then return end
    worthLaidOut = on
    for _, row in ipairs(rowControls) do LayOutRow(row, on) end
    local countB = win:GetNamedChild("SortCount")
    countB:ClearAnchors()
    countB:SetAnchor(TOPRIGHT, win, TOPRIGHT, on and -138 or -30, 252)
    countB:SetWidth(on and 100 or 140)
    win:GetNamedChild("SortWorth"):SetHidden(not on)
    win:GetNamedChild("Worth"):SetHidden(not on)
    list:ClearAnchors()
    list:SetAnchor(TOPLEFT, win, TOPLEFT, 12, 280)
    list:SetAnchor(BOTTOMRIGHT, win, BOTTOMRIGHT, -12, on and -80 or -38)
    if not on and sortKey == "worth" then sortKey, sortUp = "name", true end
end

function FIL.BrowserWorthTip(label)
    local P = FIL.Price
    FIL.Theme.ShowTip(label, { title = GetString(FURYSINVENTORYLEDGER_MARKET_VALUE),
        text = P.HowText() .. GetString(FURYSINVENTORYLEDGER_ONLY_ITEMS_THAT_ARE_NOT_BOUND) ..
               GetString(FURYSINVENTORYLEDGER_PRICES_ARE_LOOKED_UP_A_FEW) })
end

-- 2026.12.13.11: the list no longer uses the game's scroll list. That one lays every item out in
-- one tall scrolling area (5,000 items made it about 250,000 pixels high) and slides it behind a
-- window. Here there is no scrolling area at all: only as many rows as fit the window exist,
-- they never move, and scrolling changes which items they show. (Thanks to Dack for the pointer.)
local BAR_W = 16
local WHEEL_ROWS = 3
local shown = {}          -- the items to show, filtered and sorted
local topIndex = 0        -- how many items are scrolled away above the first row
local bar                 -- the scroll bar
local settingBar = false  -- true while this file moves the scroll bar itself
local hovered             -- the row under the mouse
local painting = false

local function RowsThatFit()
    return zo_max(1, zo_floor(list:GetHeight() / ROW_HEIGHT))
end

local function PaintRows()
    if painting or not list then return end
    painting = true
    local hoveredData = hovered and hovered.data
    local fit = RowsThatFit()
    for i = #rowControls + 1, fit do
        local row = WINDOW_MANAGER:CreateControlFromVirtual(list:GetName() .. "Row" .. i, list, "FurysInventoryLedgerBrowserRow")
        FIL.ThemeRow(row, "FurysInventoryLedgerBrowserRow")
        row:SetAnchor(TOPLEFT, list, TOPLEFT, 0, (i - 1) * ROW_HEIGHT)
        row:SetAnchor(TOPRIGHT, list, TOPRIGHT, -BAR_W, (i - 1) * ROW_HEIGHT)
        row.highlight = WINDOW_MANAGER:CreateControlFromVirtual(row:GetName() .. "Highlight", row, "ZO_ThinListHighlight")
        row:SetHandler("OnMouseWheel", function(_, delta) FIL.BrowserWheel(delta) end)
        rowControls[i] = row
        if worthLaidOut then LayOutRow(row, true) end
    end
    local maxTop = zo_max(0, #shown - fit)
    topIndex = zo_clamp(topIndex, 0, maxTop)
    for i, row in ipairs(rowControls) do
        local data = (i <= fit) and shown[topIndex + i] or nil
        row.data = data
        row:SetHidden(data == nil)
        if data then SetupRow(row, data) end
    end
    settingBar = true
    bar:SetHidden(maxTop == 0)
    bar:SetMinMax(0, zo_max(1, maxTop))
    bar:SetValue(topIndex)
    settingBar = false
    painting = false
    -- the row under the mouse may show another item now
    if hovered and hovered.data ~= hoveredData then
        local row = hovered
        FIL.BrowserRowExit(row)
        if not row:IsHidden() then FIL.BrowserRowEnter(row) end
    end
end

local function ScrollTo(index)
    local was = topIndex
    topIndex = zo_round(index)
    PaintRows()
    return topIndex ~= was
end

function FIL.BrowserWheel(delta)
    if delta ~= 0 then ScrollTo(topIndex - (delta > 0 and WHEEL_ROWS or -WHEEL_ROWS)) end
end

local function MakeList()
    list = win:GetNamedChild("List")
    list:SetMouseEnabled(true)
    list:SetHandler("OnMouseWheel", function(_, delta) FIL.BrowserWheel(delta) end)
    bar = WINDOW_MANAGER:CreateControl(list:GetName() .. "Bar", list, CT_SLIDER)
    bar:SetAnchor(TOPRIGHT, list, TOPRIGHT, 0, 0)
    bar:SetAnchor(BOTTOMRIGHT, list, BOTTOMRIGHT, 0, 0)
    bar:SetWidth(BAR_W)
    bar:SetMouseEnabled(true)
    bar:SetOrientation(ORIENTATION_VERTICAL)
    bar:SetThumbTexture("EsoUI/Art/Miscellaneous/scrollbox_elevator.dds",
        "EsoUI/Art/Miscellaneous/scrollbox_elevator_disabled.dds", nil, BAR_W, 32)
    bar:SetValueStep(1)
    bar:SetMinMax(0, 1)
    bar:SetHandler("OnValueChanged", function(_, value)
        if not settingBar then ScrollTo(value) end
    end)
    bar:SetHandler("OnMouseWheel", function(_, delta) FIL.BrowserWheel(delta) end)
    -- the window was resized, or sits beside a game window of another height
    list:SetHandler("OnRectHeightChanged", function() PaintRows() end)
end

local function Matches(entry, f)
    local info = entry.info
    if f.types and not f.types[info.cat] then return false end
    if f.slot and not f.slot[info.equip] then return false end
    if f.weight and not f.weight[info.armor] then return false end
    if f.quality and not f.quality[info.quality + QUALITY_ID] then return false end
    if f.trait and not (info.traitName and f.trait[info.traitName]) then return false end
    if f.find then
        local inSet = info.lowSet ~= "" and info.lowSet:find(f.find, 1, true)
        if f.setOnly then
            if not inSet then return false end
        elseif not (inSet or info.lowName:find(f.find, 1, true)) then
            return false
        end
    end
    return true
end

local function CurrentFilters()
    local f = {}
    if next(pickedTypes) then f.types = pickedTypes end
    f.account = Picked("Account")
    f.place = Picked("Place")
    f.slot = Picked("Slot")
    f.weight = Picked("Weight")
    f.quality = Picked("Quality")
    f.trait = Picked("Trait")
    local text = zo_strtrim(win:GetNamedChild("FindBg"):GetNamedChild("Edit"):GetText() or "")
    if text ~= "" then f.find = zo_strlower(text) end
    f.setOnly = ZO_CheckButton_IsChecked(win:GetNamedChild("SetOnly"))
    return f
end

-- "Showing: Armor + Jewelry · Head, Shoulders · Heavy · Legendary (gold)"
local function ShowingText(f)
    local parts = {}
    if f.types then
        local names = {}
        for _, cat in ipairs(TYPES) do
            if f.types[cat] then names[#names + 1] = GetString("SI_ITEMTYPEDISPLAYCATEGORY", cat) end
        end
        parts[#parts + 1] = table.concat(names, " + ")
    end
    for _, name in ipairs({ "Account", "Place", "Slot", "Weight", "Quality", "Trait" }) do
        local names = PickedNames(name)
        if #names > 0 then parts[#parts + 1] = table.concat(names, ", ") end
    end
    if f.find then parts[#parts + 1] = (f.setOnly and (GetString(FURYSINVENTORYLEDGER_SET)) or "") .. "\"" .. f.find .. "\"" end
    if #parts == 0 then return GetString(FURYSINVENTORYLEDGER_SHOWING_EVERYTHING_YOU_OWN) end
    return GetString(FURYSINVENTORYLEDGER_SHOWING) .. table.concat(parts, " \194\183 ")
end

local function SortRows(rows)
    local up = sortUp
    if sortKey == "worth" then
        -- 2026.12.16.01: most first; no price and nothing to sell at the end
        local function W(row) return row.worth or -1 end
        table.sort(rows, function(a, b)
            local x, y = W(a), W(b)
            if x ~= y then
                if up then return x > y end
                return x < y
            end
            return a.entry.info.lowName < b.entry.info.lowName
        end)
    elseif sortKey == "count" then
        table.sort(rows, function(a, b)
            if a.qty ~= b.qty then
                if up then return a.qty > b.qty end
                return a.qty < b.qty
            end
            return a.entry.info.lowName < b.entry.info.lowName
        end)
    else
        -- 2026.12.12.01: the rows arrive in name order already (FinishBuild), so by name only
        -- turns them around for Z to A and puts rows with the same name most first.
        local n = #rows
        if not up then
            for i = 1, math.floor(n / 2) do rows[i], rows[n + 1 - i] = rows[n + 1 - i], rows[i] end
        end
        local i = 1
        while i < n do
            local j = i
            local low = rows[i].entry.info.lowName
            while j < n and rows[j + 1].entry.info.lowName == low do j = j + 1 end
            if j > i then
                local run = {}
                for k = i, j do run[#run + 1] = rows[k] end
                table.sort(run, function(a, b) return a.qty > b.qty end)
                for k = i, j do rows[k] = run[k - i + 1] end
            end
            i = j + 1
        end
    end
end

local function PaintSortHeads()
    local T = FIL.Theme
    local nameB, countB = win:GetNamedChild("SortName"), win:GetNamedChild("SortCount")
    -- 2026.12.11.01: the arrow every Fury list uses (down = Z to A, or most first)
    nameB:SetText(T.HeadText(GetString(FURYSINVENTORYLEDGER_NAME), sortKey == "name", not sortUp))
    countB:SetText(T.HeadText(GetString(FURYSINVENTORYLEDGER_COUNT), sortKey == "count", sortUp))
    nameB:SetNormalFontColor((sortKey == "name" and T.VIOLET or T.BLUE):UnpackRGBA())
    countB:SetNormalFontColor((sortKey == "count" and T.VIOLET or T.BLUE):UnpackRGBA())
    nameB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    countB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    local worthB = win:GetNamedChild("SortWorth")   -- 2026.12.16.01
    worthB:SetText(T.HeadText(GetString(FURYSINVENTORYLEDGER_WORTH), sortKey == "worth", sortUp))
    worthB:SetNormalFontColor((sortKey == "worth" and T.VIOLET or T.BLUE):UnpackRGBA())
    worthB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
end

------------------------------------------------------------------------------
-- 2026.12.12.01: refreshing in steps. When the window opens beside the bag or a bank, or an
-- item moves while it shows, nothing is read or built in that same frame any more. A moment
-- later it works in small steps: first what changed since the last read, then the list of
-- everything, then the rows on screen. When nothing changed since the rows were last filled,
-- nothing is done at all. A click in the window (a filter, a sort, Find) still answers at once.
-- 2026.12.13.12: the steps run through LibAsync. A step is one item (it was about 250 items
-- every 30 milliseconds), and LibAsync runs as many each frame as this computer's frame time
-- has room for. Putting the list in name order is in steps as well (LibAsync's own sort); it
-- was one sort of the whole list in one frame.
------------------------------------------------------------------------------
local browserTask = LibAsync:Create(FIL.name .. "BrowserSteps")
local OPEN_DELAY_MS = 300     -- after the window shows, before the first step
local WAIT_MS = 100           -- while the reader reads what changed: look again this much later
local COMBAT_WAIT_MS = 1000   -- made ahead: never in a fight
local job                     -- the refresh in progress: { build =, warm = }
local shownRev                -- the data the rows on screen were filled from

local function StopSteps()
    job = nil
    browserTask:Cancel()
end

-- Answers true while it wants to be called again (LibAsync's rule for a task function).
local function Step(task)
    if not built or not job or not (open or job.warm) then
        job = nil
        return false
    end
    if not open and IsUnitInCombat("player") then
        task:Delay(COMBAT_WAIT_MS, Step)
        return false
    end
    -- 1. what changed since the last read: the reader reads it (when it is calm), this waits
    if FIL.HasPending() then
        FIL.FlushSoon()
        task:Delay(WAIT_MS, Step)
        return false
    end
    -- 2. the list of everything
    if not entries or entriesRev ~= FIL.dataRev then
        local b = job.build
        if not b or b.rev ~= FIL.dataRev then   -- a new build, or the data changed under this one
            b = NewBuild()
            b.rev, b.todo, b.at, b.sortAt = FIL.dataRev, {}, 1, 1
            FIL.EachContainer(function(cont, acctKey) b.todo[#b.todo + 1] = { cont, acctKey } end, true, FIL.GuildBanksOn())
            job.build = b
            return true
        end
        -- one item of one container
        if b.items then
            local it = b.items[b.item]
            if it then
                AddOne(b, b.place, it)
                b.item = b.item + 1
            else
                b.items, b.place = nil, nil
            end
            return true
        end
        local t = b.todo[b.at]
        if t then
            b.at = b.at + 1
            b.place = ContainerPlace(t[1], t[2])
            if b.place then b.items, b.item = FIL.Items(t[1]), 1 end
            return true
        end
        -- each item's places, most first
        local entry = b.out[b.sortAt]
        if entry then
            if #entry.places > 1 then table.sort(entry.places, MostFirst) end
            b.sortAt = b.sortAt + 1
            return true
        end
        -- the items in name order: LibAsync sorts in steps, then calls this function again
        if not b.sorted then
            b.sorted = true
            task:Sort(b.out, ByLowName)
            return true
        end
        traitsSeen = b.traits
        entries, entriesRev = b.out, b.rev
        job.build = nil
        return true
    end
    -- 3. the rows on screen, only when they are out of date
    job = nil
    if open and shownRev ~= FIL.dataRev then FIL.RefreshBrowser() end
    return false
end

-- Starts the steps `delay` milliseconds from now. Steps under way stop first. A build that was
-- in the middle of its sort does the sort again (a list half in order is still the whole list).
local function StartSteps(delay)
    browserTask:Cancel()
    if job and job.build then job.build.sorted = nil end
    browserTask:Delay(delay, Step)
end

-- Brings the window up to date a moment from now, in steps. Does nothing while it is closed.
function FIL.QueueBrowserRefresh(delay)
    if not built or not open then return end
    job = job or {}
    StartSteps(delay or OPEN_DELAY_MS)
end

function FIL.RefreshBrowser()
    if not built or not open then return end
    StopSteps()   -- everything is done here and now
    local all = Entries()
    shownRev = FIL.dataRev
    FillAccounts()
    FillTraits()
    FillPlaces()
    local f = CurrentFilters()
    local rows, pieces = {}, 0
    -- 2026.12.16.01: market value of each row, when it is on
    local P = FIL.Price
    local worthOn = WorthWanted()
    LayOutWorth(worthOn)
    if worthOn then P.Begin() end
    local total, reading, noPrice = 0, false, 0
    for _, entry in ipairs(all) do
        if Matches(entry, f) then
            local qty, places = 0, entry.places
            if f.account or f.place then
                places = {}
                for _, p in ipairs(entry.places) do
                    if (not f.account or f.account[p.acct] or p.kind == "guildbank") and (not f.place or f.place[p.kind]) then
                        places[#places + 1] = p
                        qty = qty + p.qty
                    end
                end
            else
                for _, p in ipairs(places) do qty = qty + p.qty end
            end
            if qty > 0 then
                local row = { entry = entry, qty = qty, places = places, sell = 0 }
                if worthOn then
                    for _, p in ipairs(places) do row.sell = row.sell + (p.sell or 0) end
                    if row.sell > 0 then
                        local worth = P.Worth(entry.link, row.sell)
                        if worth == nil then
                            P.Want(entry.link)
                            reading = true
                        elseif P.Get(entry.link) == false then
                            row.worth = false
                            noPrice = noPrice + 1
                        else
                            row.worth = worth
                            total = total + worth
                        end
                    end
                end
                rows[#rows + 1] = row
                pieces = pieces + qty
            end
        end
    end
    SortRows(rows)
    shown = rows
    PaintRows()   -- 2026.12.13.11: fixed rows, no scrolling area (see PaintRows)
    win:GetNamedChild("Showing"):SetText(ShowingText(f))
    if worthOn then
        local T = FIL.Theme
        local lines = {}
        if reading then
            lines[1] = GetString(FURYSINVENTORYLEDGER_WORTH_READING_PRICES)
        else
            lines[1] = GetString(FURYSINVENTORYLEDGER_WORTH_ABOUT) .. T.GOLD:Colorize(ZO_CommaDelimitNumber(total)) .. GetString(FURYSINVENTORYLEDGER_GOLD)
        end
        local old = P.OldText()
        if old then lines[#lines + 1] = T.WARN:Colorize(old) end
        if noPrice > 0 and not reading then
            lines[#lines + 1] = T.WARN:Colorize(zo_strformat(GetString(FURYSINVENTORYLEDGER_ITEMS_HAVE_NO_PRICE_AND_ARE), ZO_CommaDelimitNumber(noPrice)))
        end
        win:GetNamedChild("Worth"):SetText(table.concat(lines, "  "))
        if reading then
            P.Warm("browser", function() if open then FIL.RefreshBrowser() end end)
        end
    end
    win:GetNamedChild("Footer"):SetText(zo_strformat(GetString(FURYSINVENTORYLEDGER_ITEMS_PIECES_DOUBLE_CLICK_LINK_IN),
        ZO_CommaDelimitNumber(#rows), ZO_CommaDelimitNumber(pieces)))
    PaintSortHeads()
end

function FIL.SortBrowser(key)
    if sortKey == key then sortUp = not sortUp else sortKey, sortUp = key, true end
    FIL.RefreshBrowser()
end

function FIL.OnBrowserFind()
    FIL.RefreshBrowser()
end

function FIL.ToggleSetOnly()
    local box = win:GetNamedChild("SetOnly")
    ZO_CheckButton_SetCheckState(box, not ZO_CheckButton_IsChecked(box))
    FIL.RefreshBrowser()
end

function FIL.ClearBrowserFilters()
    pickedTypes = {}
    PaintTypes()
    for name in pairs(drops) do
        picks[name] = 0
        PaintPicker(name)
    end
    win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetText("")
    ZO_CheckButton_SetCheckState(win:GetNamedChild("SetOnly"), false)
    FIL.RefreshBrowser()
end

local function SetFind(text, setOnly)
    ZO_CheckButton_SetCheckState(win:GetNamedChild("SetOnly"), setOnly == true)
    win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetText(text)   -- refreshes through OnTextChanged
    FIL.RefreshBrowser()
end

function FIL.ShowingTip(label)
    if label:WasTruncated() then FIL.Theme.ShowTip(label, label:GetText()) end
end

------------------------------------------------------------------------------
-- Row mouse: hover shows the item, double-click links it, right-click has more
------------------------------------------------------------------------------
local function ChatLink(link)
    return (link:gsub("^|H0:", "|H1:"))
end

function FIL.BrowserRowEnter(row)
    hovered = row
    if row.highlight then row.highlight:SetAlpha(1) end
    local data = row.data
    if not data then return end
    local link = data.entry.link
    if link and link:find(":item:", 1, true) then
        InitializeTooltip(ItemTooltip, row, RIGHT, -12, 0, LEFT)
        ItemTooltip:SetLink(link)
    else
        local lines = {}
        for _, p in ipairs(data.places) do lines[#lines + 1] = p.label .. " x " .. ZO_CommaDelimitNumber(p.qty) end
        FIL.Theme.ShowTip(row, { title = data.entry.info.name, text = table.concat(lines, "\n") })
    end
end

function FIL.BrowserRowExit(row)
    if hovered == row then hovered = nil end
    if row.highlight then row.highlight:SetAlpha(0) end
    ClearTooltip(ItemTooltip)
    FIL.Theme.HideTip()
end

function FIL.BrowserRowDoubleClick(row, button)
    if button ~= MOUSE_BUTTON_INDEX_LEFT or not row.data then return end
    local link = row.data.entry.link
    if link then ZO_LinkHandler_InsertLink(ChatLink(link)) end
end

function FIL.BrowserRowClick(row, button, upInside)
    if button ~= MOUSE_BUTTON_INDEX_RIGHT or not upInside or not row.data then return end
    local entry = row.data.entry
    ClearMenu()
    if entry.link then
        AddMenuItem(GetString(FURYSINVENTORYLEDGER_LINK_IN_CHAT), function() ZO_LinkHandler_InsertLink(ChatLink(entry.link)) end)
    end
    AddMenuItem(GetString(FURYSINVENTORYLEDGER_SHOW_ONLY_THIS_ITEM), function() SetFind(entry.info.name, false) end)
    if entry.info.set and entry.info.set ~= "" then
        AddMenuItem(GetString(FURYSINVENTORYLEDGER_SHOW_THIS_SET), function() SetFind(entry.info.set, true) end)
    end
    ShowMenu(row)
end

------------------------------------------------------------------------------
-- Gold and bag space pop-ups
------------------------------------------------------------------------------
-- 2026.12.08.09: every currency, all accounts together, then gold per account. Hover or click the coin.
local CURRENCY_WALLETS = { ["Wallet"] = true, ["Bank Wallet"] = true, ["Account Wallet"] = true }

local function GoldTip()
    local T = FIL.Theme
    local gold = zo_strformat("<<1>>", GetCurrencyName(CURT_MONEY, false, false))
    local perAccount, totals, names = {}, {}, {}
    FIL.EachContainer(function(cont, acctKey)
        if CURRENCY_WALLETS[cont.container] then
            for _, it in ipairs(FIL.Items(cont)) do
                if it.cur and it.n then
                    if not totals[it.n] then totals[it.n] = 0; names[#names + 1] = it.n end
                    totals[it.n] = totals[it.n] + it.q
                    if it.n == gold then perAccount[acctKey] = (perAccount[acctKey] or 0) + it.q end
                end
            end
        end
    end, true)
    -- 2026.12.13.04: gold first, the rest A to Z. The old test said "gold comes before gold",
    -- which the game's sort can refuse with an error.
    table.sort(names, function(a, b)
        if (a == gold) ~= (b == gold) then return a == gold end
        return a < b
    end)
    local lines = {}
    for _, n in ipairs(names) do
        local amount = ZO_CommaDelimitNumber(totals[n])
        if n == gold then amount = T.Secret(amount) end
        lines[#lines + 1] = n .. ": " .. amount
    end
    local keys = {}
    for k in pairs(perAccount) do keys[#keys + 1] = k end
    table.sort(keys, function(a, b) return perAccount[a] > perAccount[b] end)
    if #keys > 1 then
        lines[#lines + 1] = ""
        lines[#lines + 1] = gold .. GetString(FURYSINVENTORYLEDGER_PER_ACCOUNT)
        for _, k in ipairs(keys) do
            lines[#lines + 1] = ShortAccount(k) .. ": " .. T.Secret(ZO_CommaDelimitNumber(perAccount[k]))
        end
    end
    return { title = GetString(FURYSINVENTORYLEDGER_CURRENCIES_ALL_ACCOUNTS),
             text = (#names > 0 and table.concat(lines, "\n") or GetString(FURYSINVENTORYLEDGER_NO_CURRENCIES_READ_YET)) .. GetString(FURYSINVENTORYLEDGER_CHARACTERS_BANK_AND_ACCOUNT_WIDE_TOGETHER) }
end

local SPACE_LINES = 12

local function SpaceTip()
    local bags, banks = {}, {}
    FIL.EachContainer(function(cont, acctKey)
        if cont.size and cont.used then
            local free = cont.size - cont.used
            if cont.container == "Backpack" then
                bags[#bags + 1] = { text = FIL.AccountPrefix(acctKey) .. cont.owner, free = free, size = cont.size }
            elseif cont.location == "Bank" then
                banks[#banks + 1] = { text = ShortAccount(acctKey) .. GetString(FURYSINVENTORYLEDGER_BANK_2), free = free, size = cont.size }
            end
        end
    end, true)
    local function byFree(a, b) return a.free < b.free end
    table.sort(bags, byFree)
    table.sort(banks, byFree)
    local lines = {}
    for i, b in ipairs(bags) do
        if i > SPACE_LINES then lines[#lines + 1] = zo_strformat(GetString(FURYSINVENTORYLEDGER_AND_MORE_CHARACTERS), #bags - SPACE_LINES) break end
        lines[#lines + 1] = zo_strformat(GetString(FURYSINVENTORYLEDGER_FREE_OF), b.text, b.free, b.size)
    end
    if #banks > 0 then lines[#lines + 1] = "" end
    for _, b in ipairs(banks) do
        lines[#lines + 1] = zo_strformat(GetString(FURYSINVENTORYLEDGER_FREE_OF), b.text, b.free, b.size)
    end
    return { title = GetString(FURYSINVENTORYLEDGER_BAG_SPACE_FULLEST_FIRST), text = #lines > 0 and table.concat(lines, "\n") or GetString(FURYSINVENTORYLEDGER_NOTHING_READ_YET) }
end

------------------------------------------------------------------------------
-- Where it sits: beside the game's bag panel, or on its own where you put it
------------------------------------------------------------------------------
local function IsAlone()
    return SCENE_MANAGER:IsShowing(FIL.BROWSER_SCENE)
end

-- 2026.12.08.10: movable and resizable both beside the bag and on its own. Each keeps its own
-- place and size (SV.browserSpots.dock / .alone); until you move it, it sits beside the bag panel.
local WIDTH, HEIGHT, MIN_W, MIN_H = 560, 780, 560, 480

local function Spots()
    local sv = FIL.GetSV()
    sv.browserSpots = sv.browserSpots or {}
    return sv.browserSpots
end

local function SpotKey() return IsAlone() and "alone" or "dock" end

local function Place()
    local spot = Spots()[SpotKey()]
    win:ClearAnchors()
    if spot then
        win:SetDimensions(zo_max(spot.w, MIN_W), zo_max(spot.h, MIN_H))
        win:SetAnchor(TOPLEFT, GuiRoot, TOPLEFT, spot.x, spot.y)
    elseif IsAlone() then
        win:SetDimensions(WIDTH, HEIGHT)
        win:SetAnchor(CENTER, GuiRoot, CENTER, 0, 0)
    else
        win:SetWidth(WIDTH)
        win:SetAnchor(TOPRIGHT, ZO_SharedRightPanelBackground, TOPLEFT, -DOCK_GAP, -20)
        win:SetAnchor(BOTTOMRIGHT, ZO_SharedRightPanelBackground, BOTTOMLEFT, -DOCK_GAP, -30)
    end
end

local function SaveSpot()
    Spots()[SpotKey()] = { x = zo_round(win:GetLeft()), y = zo_round(win:GetTop()),
                           w = zo_round(win:GetWidth()), h = zo_round(win:GetHeight()) }
end

function FIL.BrowserMoved()
    if open then SaveSpot() end
end

-- Settings button: back beside the bag, and the window's own place, at their first size.
function FIL.ResetBrowserSpot()
    local sv = FIL.GetSV()
    sv.browserSpots = nil
    sv.browserPos = nil
    if built and open then Place() end
end

-- While the window shows, items you move show up in it a moment later.
local function OnItemsChanged()
    EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
    EVENT_MANAGER:RegisterForUpdate(FIL.name .. "BrowserRefresh", REFRESH_MS, function()
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
        FIL.QueueBrowserRefresh(0)   -- 2026.12.12.01: in steps, not all in one frame
    end)
end

local function Listen(on)
    if on == listening then return end
    listening = on
    local name = FIL.name .. "Browser"
    if on then
        EVENT_MANAGER:RegisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, OnItemsChanged)
        EVENT_MANAGER:AddFilterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE, REGISTER_FILTER_INVENTORY_UPDATE_REASON, INVENTORY_UPDATE_REASON_DEFAULT)
    else
        EVENT_MANAGER:UnregisterForEvent(name, EVENT_INVENTORY_SINGLE_SLOT_UPDATE)
        EVENT_MANAGER:UnregisterForUpdate(FIL.name .. "BrowserRefresh")
    end
end

------------------------------------------------------------------------------
-- Building it (the first time it is needed)
------------------------------------------------------------------------------
local function Build()
    if built then return end
    built = true
    win = FurysInventoryLedgerBrowser
    local T = FIL.Theme
    T.Window(win)
    T.SetTitle(win, FIL.title, FIL.version)
    T.CloseTip(win:GetNamedChild("Close"))
    T.Resizable(win, { minW = MIN_W, minH = MIN_H, save = SaveSpot, moved = SaveSpot })

    MakeList()

    -- 2026.12.11.01: the six pickers are Fury drop-downs (tick several), and stay as you left them.
    local settings = FIL.GetSettings()
    if type(settings.browserPicks) ~= "table" then settings.browserPicks = {} end
    picks = settings.browserPicks
    for name in pairs(PICKERS) do
        if picks[name] == nil then picks[name] = 0 end
        MakePicker(name)
    end
    -- 2026.12.13.06: quality picks saved by earlier builds move to the new ids, once
    if not settings.qualityIds then
        if type(picks.Quality) == "table" then
            local moved = {}
            for q in pairs(picks.Quality) do moved[q + QUALITY_ID] = true end
            picks.Quality = next(moved) and moved or 0
        elseif type(picks.Quality) == "number" and picks.Quality ~= 0 then
            picks.Quality = picks.Quality + QUALITY_ID
        end
        settings.qualityIds = true
    end
    FillPlaces()
    local slots = EnumChoices("SI_EQUIPTYPE", SLOTS)
    table.sort(slots, function(a, b) return a.name < b.name end)
    Fill("Slot", slots)
    Fill("Weight", EnumChoices("SI_ARMORTYPE", { ARMORTYPE_LIGHT, ARMORTYPE_MEDIUM, ARMORTYPE_HEAVY }))
    local qualities = {}
    for q = ITEM_DISPLAY_QUALITY_TRASH, ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE do
        qualities[#qualities + 1] = { name = GetString("SI_ITEMDISPLAYQUALITY", q) .. " (" .. (QUALITY_WORD[q] or "") .. ")", value = q + QUALITY_ID }
    end
    Fill("Quality", qualities)
    T.Tip(win:GetNamedChild("Gold"), GoldTip)
    win:GetNamedChild("Gold"):SetHandler("OnClicked", function(self) T.ShowTip(self, GoldTip()) end)
    T.Tip(win:GetNamedChild("Space"), SpaceTip)

    MakeTypeButtons()
    PaintTypes()
    ZO_CheckButton_SetToggleFunction(win:GetNamedChild("SetOnly"), function() FIL.RefreshBrowser() end)
    T.Tip(win:GetNamedChild("SetOnly"), GetString(FURYSINVENTORYLEDGER_THE_FIND_BOX_LOOKS_AT_SET))
    win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText(GetString(FURYSINVENTORYLEDGER_FIND_AN_ITEM_OR_SET))
    T.SkinAll(win)

    -- Its own scene for opening it alone (Esc closes it); the same piece sits in the game's screens.
    fragment = ZO_SimpleSceneFragment:New(win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            open = true
            Place()
            Listen(true)
            -- 2026.12.12.01: nothing is read or built in the frame the bag or bank opens
            FIL.QueueBrowserRefresh()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            open = false
            StopSteps()
            Listen(false)
            ClearTooltip(ItemTooltip)
        end
    end)
    local scene = ZO_Scene:New(FIL.BROWSER_SCENE, SCENE_MANAGER)
    scene:AddFragmentGroup(FRAGMENT_GROUP.MOUSE_DRIVEN_UI_WINDOW)
    scene:AddFragment(fragment)
end

-- Adds or takes the window off the game's screens, as the settings say.
function FIL.ApplyBrowserDock()
    local dock = FIL.GetSettings().browserDock or {}
    local any = false
    for _, d in ipairs(DOCK_SCENES) do any = any or dock[d.key] end
    if not any and not built then return end   -- off means off: nothing built
    Build()
    for _, d in ipairs(DOCK_SCENES) do
        local scene = SCENE_MANAGER:GetScene(d.scene)
        if scene then
            if dock[d.key] then
                if not scene:HasFragment(fragment) then scene:AddFragment(fragment) end
            elseif scene:HasFragment(fragment) then
                scene:RemoveFragment(fragment)
            end
        end
    end
end

function FIL.ToggleBrowser()
    Build()
    if IsAlone() then
        SCENE_MANAGER:Hide(FIL.BROWSER_SCENE)
    else
        SCENE_MANAGER:Show(FIL.BROWSER_SCENE)
    end
end

function FIL.CloseBrowser()
    if IsAlone() then
        SCENE_MANAGER:Hide(FIL.BROWSER_SCENE)
    else
        SCENE_MANAGER:ShowBaseScene()   -- docked: close the bag screen it sits in, like Esc does
    end
end

-- 25 seconds after login, the list is made ahead when the window sits beside a game screen, so
-- the first bag opening is quick.
function FIL.WarmBrowser()
    -- 2026.12.12.01: in steps too, and never in a fight
    if not built or job then return end
    job = { warm = true }
    StartSteps(0)
end
