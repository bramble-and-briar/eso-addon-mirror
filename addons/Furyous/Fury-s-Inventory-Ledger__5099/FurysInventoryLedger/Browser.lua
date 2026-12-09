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

local ROW_TYPE   = 1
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
local drops = {}             -- filter name -> ZO_ComboBox object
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
            info.key = table.concat({ id, info.quality, info.trait or 0, GetItemLinkRequiredChampionPoints(link) or 0,
                GetItemLinkRequiredLevel(link) or 0 }, ":")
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

local function BuildEntries()
    local byKey, out = {}, {}
    traitsSeen = {}
    FIL.EachContainer(function(cont, acctKey)
        local kind = FIL.PlaceKind(cont)
        if not kind then return end
        -- a guild bank is the same on every account, so it carries no @name
        local label = (kind == "guildbank" and "" or FIL.AccountPrefix(acctKey)) .. FIL.PlaceLabel(cont)
        for _, it in ipairs(FIL.Items(cont)) do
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
            if info then
                local entry = byKey[info.key]
                if not entry then
                    entry = { info = info, link = it.l, places = {}, byLabel = {} }
                    byKey[info.key] = entry
                    out[#out + 1] = entry
                end
                local p = entry.byLabel[label]
                if not p then
                    p = { label = label, kind = kind, acct = acctKey, qty = 0 }
                    entry.byLabel[label] = p
                    entry.places[#entry.places + 1] = p
                end
                p.qty = p.qty + it.q
                if info.traitName and info.traitName ~= "" then traitsSeen[info.traitName] = true end
            end
        end
    end, true, FIL.GuildBanksOn())
    for _, entry in ipairs(out) do
        table.sort(entry.places, function(a, b)
            if a.qty ~= b.qty then return a.qty > b.qty end
            return a.label < b.label
        end)
    end
    return out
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
    local set, any = {}, false
    for _, item in ipairs(drops[name]:GetSelectedItemData()) do
        set[item.value] = true
        any = true
    end
    return any and set or nil
end

local function PickedNames(name)
    local names = {}
    for _, item in ipairs(drops[name]:GetSelectedItemData()) do names[#names + 1] = item.name end
    return names
end

-- Fills a picker with { name, value } choices. Picks whose value is still offered stay picked.
local function Fill(name, choices)
    local drop = drops[name]
    local keep = Picked(name) or {}
    drop:ClearItems()
    local picked = {}
    for _, choice in ipairs(choices) do
        local item = drop:CreateItemEntry(choice.name, function() FIL.RefreshBrowser() end)
        item.value = choice.value
        drop:AddItem(item, ZO_COMBOBOX_SUPPRESS_UPDATE)
        if keep[choice.value] then picked[#picked + 1] = item end
    end
    drop:UpdateItems()
    for _, item in ipairs(picked) do drop:AddItemToSelected(item) end
    drop:RefreshSelectedItemText()
end

local function MakePicker(name, noneText)
    local control = win:GetNamedChild(name)
    local drop = ZO_ComboBox_ObjectFromContainer(control)
    drop:SetSortsItems(false)
    drop:SetFont(FIL.Theme.FONT_SMALL)
    drop:EnableMultiSelect("<<1>> picked", noneText)
    -- The box names what is picked ("Head, Shoulders") instead of the game's "2 Entries Selected".
    drop.RefreshSelectedItemText = function(self)
        local names = {}
        for _, item in ipairs(self:GetSelectedItemData()) do names[#names + 1] = item.name end
        self:SetSelectedItemText(#names > 0 and table.concat(names, ", ") or noneText)
    end
    drop:RefreshSelectedItemText()
    drops[name] = drop
    return drop
end

local function EnumChoices(prefix, values)
    local out = {}
    for _, v in ipairs(values) do out[#out + 1] = { name = GetString(prefix, v), value = v } end
    return out
end

-- Quality names with the color the game draws them in, in words, so color is never the only sign.
local QUALITY_WORD = {
    [ITEM_DISPLAY_QUALITY_TRASH] = "gray", [ITEM_DISPLAY_QUALITY_NORMAL] = "white",
    [ITEM_DISPLAY_QUALITY_MAGIC] = "green", [ITEM_DISPLAY_QUALITY_ARCANE] = "blue",
    [ITEM_DISPLAY_QUALITY_ARTIFACT] = "purple", [ITEM_DISPLAY_QUALITY_LEGENDARY] = "gold",
    [ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE] = "orange",
}

local PLACE_CHOICES = {
    { name = "Bags", value = "bag" },
    { name = "Worn", value = "worn" },
    { name = "Companions", value = "companion" },
    { name = "Bank", value = "bank" },
    { name = "Craft bag", value = "craft" },
    { name = "House storage", value = "storage" },
    { name = "Furniture Vault", value = "vault" },
    { name = "Placed in houses", value = "placed" },
}
local GUILD_CHOICE = { name = "Guild banks", value = "guildbank" }   -- 2026.12.08.14, with Read guild banks on
local placeWithGuild                                                  -- what the Place picker was filled with

local function FillPlaces()
    local on = FIL.GuildBanksOn()
    if on == placeWithGuild then return end
    placeWithGuild = on
    local choices = {}
    for _, c in ipairs(PLACE_CHOICES) do choices[#choices + 1] = c end
    if on then choices[#choices + 1] = GUILD_CHOICE end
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
        T.Tip(b, cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL and "All types" or
            { title = name, text = "Click: show only " .. name .. ".\nCtrl+click: add it to the types already picked, or take it away." })
        typeButtons[cat] = b
        prev = b
    end
    local hint = WINDOW_MANAGER:CreateControl(holder:GetName() .. "Hint", holder, CT_LABEL)
    hint:SetFont("$(ANTIQUE_FONT)|14|soft-shadow-thin")
    T.Paint(hint, T.MUTED)
    hint:SetAnchor(LEFT, prev, RIGHT, 10, 0)
    hint:SetText("Click: one type\nCtrl+click: add more")
end

------------------------------------------------------------------------------
-- The list
------------------------------------------------------------------------------
local function WhereText(places)
    local parts = {}
    for i, p in ipairs(places) do
        if i > WHERE_MAX then
            parts[#parts + 1] = zo_strformat("+<<1>> more", #places - WHERE_MAX)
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
    row.data = data
end

local function Matches(entry, f)
    local info = entry.info
    if f.types and not f.types[info.cat] then return false end
    if f.slot and not f.slot[info.equip] then return false end
    if f.weight and not f.weight[info.armor] then return false end
    if f.quality and not f.quality[info.quality] then return false end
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
    if f.find then parts[#parts + 1] = (f.setOnly and "set " or "") .. "\"" .. f.find .. "\"" end
    if #parts == 0 then return "Showing everything you own" end
    return "Showing: " .. table.concat(parts, " \194\183 ")
end

local function SortRows(rows)
    local up = sortUp
    if sortKey == "count" then
        table.sort(rows, function(a, b)
            if a.qty ~= b.qty then
                if up then return a.qty > b.qty end
                return a.qty < b.qty
            end
            return a.entry.info.lowName < b.entry.info.lowName
        end)
    else
        table.sort(rows, function(a, b)
            local x, y = a.entry.info.lowName, b.entry.info.lowName
            if x ~= y then
                if up then return x < y end
                return x > y
            end
            return a.qty > b.qty
        end)
    end
end

local function PaintSortHeads()
    local T = FIL.Theme
    local nameB, countB = win:GetNamedChild("SortName"), win:GetNamedChild("SortCount")
    nameB:SetText(sortKey == "name" and (sortUp and "Name (A to Z)" or "Name (Z to A)") or "Name")
    countB:SetText(sortKey == "count" and (sortUp and "Count (most first)" or "Count (fewest first)") or "Count")
    nameB:SetNormalFontColor((sortKey == "name" and T.VIOLET or T.BLUE):UnpackRGBA())
    countB:SetNormalFontColor((sortKey == "count" and T.VIOLET or T.BLUE):UnpackRGBA())
    nameB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
    countB:SetMouseOverFontColor(T.TEXT:UnpackRGBA())
end

function FIL.RefreshBrowser()
    if not built or not open then return end
    local all = Entries()
    FillAccounts()
    FillTraits()
    FillPlaces()
    local f = CurrentFilters()
    local rows, pieces = {}, 0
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
                rows[#rows + 1] = { entry = entry, qty = qty, places = places }
                pieces = pieces + qty
            end
        end
    end
    SortRows(rows)
    local data = ZO_ScrollList_GetDataList(list)
    ZO_ScrollList_Clear(list)
    for _, r in ipairs(rows) do
        data[#data + 1] = ZO_ScrollList_CreateDataEntry(ROW_TYPE, r)
    end
    ZO_ScrollList_Commit(list)
    win:GetNamedChild("Showing"):SetText(ShowingText(f))
    win:GetNamedChild("Footer"):SetText(zo_strformat("<<1>> items, <<2>> pieces.  Double-click: link in chat.  Right-click: more.",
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
    for _, drop in pairs(drops) do drop:ClearAllSelections() end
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
    ZO_ScrollList_MouseEnter(list, row)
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
    ZO_ScrollList_MouseExit(list, row)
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
        AddMenuItem("Link in chat", function() ZO_LinkHandler_InsertLink(ChatLink(entry.link)) end)
    end
    AddMenuItem("Show only this item", function() SetFind(entry.info.name, false) end)
    if entry.info.set and entry.info.set ~= "" then
        AddMenuItem("Show this set", function() SetFind(entry.info.set, true) end)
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
    table.sort(names, function(a, b)
        if a == gold or b == gold then return a == gold end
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
        lines[#lines + 1] = gold .. " per account:"
        for _, k in ipairs(keys) do
            lines[#lines + 1] = ShortAccount(k) .. ": " .. T.Secret(ZO_CommaDelimitNumber(perAccount[k]))
        end
    end
    return { title = "Currencies, all accounts",
             text = (#names > 0 and table.concat(lines, "\n") or "No currencies read yet.") .. "\nCharacters, bank and account-wide together." }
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
                banks[#banks + 1] = { text = ShortAccount(acctKey) .. " bank", free = free, size = cont.size }
            end
        end
    end, true)
    local function byFree(a, b) return a.free < b.free end
    table.sort(bags, byFree)
    table.sort(banks, byFree)
    local lines = {}
    for i, b in ipairs(bags) do
        if i > SPACE_LINES then lines[#lines + 1] = zo_strformat("and <<1>> more characters", #bags - SPACE_LINES) break end
        lines[#lines + 1] = zo_strformat("<<1>>: <<2>> free of <<3>>", b.text, b.free, b.size)
    end
    if #banks > 0 then lines[#lines + 1] = "" end
    for _, b in ipairs(banks) do
        lines[#lines + 1] = zo_strformat("<<1>>: <<2>> free of <<3>>", b.text, b.free, b.size)
    end
    return { title = "Bag space, fullest first", text = #lines > 0 and table.concat(lines, "\n") or "Nothing read yet." }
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
        FIL.RefreshBrowser()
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

    list = win:GetNamedChild("List")
    ZO_ScrollList_AddDataType(list, ROW_TYPE, "FurysInventoryLedgerBrowserRow", ROW_HEIGHT, SetupRow)
    ZO_ScrollList_EnableHighlight(list, "ZO_ThinListHighlight")

    MakePicker("Account", "All accounts")
    MakePicker("Place", "All places")
    MakePicker("Slot", "Any slot")
    MakePicker("Weight", "Any weight")
    MakePicker("Quality", "Any quality")
    MakePicker("Trait", "Any trait")
    FillPlaces()
    Fill("Slot", EnumChoices("SI_EQUIPTYPE", SLOTS))
    Fill("Weight", EnumChoices("SI_ARMORTYPE", { ARMORTYPE_LIGHT, ARMORTYPE_MEDIUM, ARMORTYPE_HEAVY }))
    local qualities = {}
    for q = ITEM_DISPLAY_QUALITY_TRASH, ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE do
        qualities[#qualities + 1] = { name = GetString("SI_ITEMDISPLAYQUALITY", q) .. " (" .. (QUALITY_WORD[q] or "") .. ")", value = q }
    end
    Fill("Quality", qualities)
    T.Tip(win:GetNamedChild("Account"), "Accounts. Pick one or more; none picked shows every account read so far.")
    T.Tip(win:GetNamedChild("Place"), "Places. Pick one or more; none picked shows everywhere.")
    T.Tip(win:GetNamedChild("Slot"), "Where the gear is worn. Pick one or more.")
    T.Tip(win:GetNamedChild("Weight"), "Armor weight. Pick one or more.")
    T.Tip(win:GetNamedChild("Quality"), "Quality. Pick one or more.")
    T.Tip(win:GetNamedChild("Trait"), "Trait. Only traits you own are listed. Pick one or more.")
    T.Tip(win:GetNamedChild("Gold"), GoldTip)
    win:GetNamedChild("Gold"):SetHandler("OnClicked", function(self) T.ShowTip(self, GoldTip()) end)
    T.Tip(win:GetNamedChild("Space"), SpaceTip)

    MakeTypeButtons()
    PaintTypes()
    ZO_CheckButton_SetToggleFunction(win:GetNamedChild("SetOnly"), function() FIL.RefreshBrowser() end)
    T.Tip(win:GetNamedChild("SetOnly"), "The Find box looks at set names only.")
    win:GetNamedChild("FindBg"):GetNamedChild("Edit"):SetDefaultText("Find an item or set")
    T.SkinAll(win)

    -- Its own scene for opening it alone (Esc closes it); the same piece sits in the game's screens.
    fragment = ZO_SimpleSceneFragment:New(win)
    fragment:RegisterCallback("StateChange", function(_, newState)
        if newState == SCENE_FRAGMENT_SHOWING then
            open = true
            Place()
            Listen(true)
            FIL.RefreshBrowser()
        elseif newState == SCENE_FRAGMENT_HIDDEN then
            open = false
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
    if built then Entries() end
end
