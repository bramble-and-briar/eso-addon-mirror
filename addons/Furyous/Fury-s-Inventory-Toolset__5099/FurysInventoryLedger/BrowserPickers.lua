-- The inventory window: the drop-downs and the item type buttons. See Browser.lua.

local FIL = FurysInventoryLedger
local I = FIL.browserInner
local drops, PICKERS, TYPES, ShortAccount = I.drops, I.PICKERS, I.TYPES, I.ShortAccount

local choicesOf = {}         -- filter name -> { { id =, label = }, ... }, the "all" line first
local typeButtons = {}       -- display category -> button
local accountsKey            -- the accounts the Account picker was filled with
local traitsKey              -- the traits the Trait picker was filled with

-- Multi-select pickers (the game's own dropdown, with several picks)
local function Picked(name)
    local value = I.picks[name]
    if type(value) == "table" and next(value) then return value end
    return nil
end

local function PickedNames(name)
    local names, value = {}, I.picks[name]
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
    T.SetDrop(button, { choices = choicesOf[name], value = I.picks[name], multi = true, allId = 0, tip = def.tip,
        onPick = function(value)
            I.picks[name] = value
            PaintPicker(name)
            FIL.RefreshBrowser()
        end })
    I.picks[name] = button.furyDrop.value
    local room = def.width or button:GetWidth()
    local names = PickedNames(name)
    if #names > 1 and room > 0 and button:GetLabelControl():GetTextWidth() + 16 > room then
        button:SetText(string.format(GetString(SI_LIBFURY_PICKED), #names) .. T.ARROW)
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
    drops[name] = T.DropButton(I.win:GetNamedChild(name), function() return PICKERS[name].tip .. "\n" .. T.MULTI_HINT end)
    return drops[name]
end

local function EnumChoices(prefix, values)
    local out = {}
    for _, v in ipairs(values) do out[#out + 1] = { name = GetString(prefix, v), value = v } end
    return out
end

-- Quality names with the color the game draws them in, in words, so color is never the only sign. Each
-- quality's pick id is its number plus one. Gray (Worn) is number 0, the same id as "Any quality", so
-- it could not be unticked and always showed as picked.
local QUALITY_ID = 1

local QUALITY_WORD = {
    [ITEM_DISPLAY_QUALITY_TRASH] = "gray", [ITEM_DISPLAY_QUALITY_NORMAL] = "white",
    [ITEM_DISPLAY_QUALITY_MAGIC] = "green", [ITEM_DISPLAY_QUALITY_ARCANE] = "blue",
    [ITEM_DISPLAY_QUALITY_ARTIFACT] = "purple", [ITEM_DISPLAY_QUALITY_LEGENDARY] = "gold",
    [ITEM_DISPLAY_QUALITY_MYTHIC_OVERRIDE] = "orange",
}

local PLACE_CHOICES = {
    { name = GetString(SI_FURYSINVENTORYLEDGER_BAGS), value = "bag" },
    { name = GetString(SI_FURYSINVENTORYLEDGER_WORN), value = "worn" },
    { name = GetString(SI_MAPFILTER14), value = "companion" },
    { name = GetString(SI_BAG2), value = "bank" },
    { name = GetString(SI_FURYSINVENTORYLEDGER_CRAFT_BAG), value = "craft" },
    { name = GetString(SI_FURYSINVENTORYLEDGER_HOUSE_STORAGE), value = "storage" },
    { name = GetString(SI_FURYSINVENTORYLEDGER_FURNITURE_VAULT), value = "vault" },
    { name = GetString(SI_FURYSINVENTORYLEDGER_PLACED_IN_HOUSES), value = "placed" },
}
local GUILD_CHOICE = { name = GetString(SI_LIBFURY_W_GUILD_BANKS), value = "guildbank" }   -- with Read guild banks on
local placeWithGuild                                                  -- what the Place picker was filled with

local function FillPlaces()
    local on = FIL.GuildBanksOn()
    if on == placeWithGuild then return end
    placeWithGuild = on
    local choices = {}
    for _, c in ipairs(PLACE_CHOICES) do choices[#choices + 1] = c end
    if on then choices[#choices + 1] = GUILD_CHOICE end
    table.sort(choices, function(a, b) return a.name < b.name end)   -- A to Z
    Fill("Place", choices)
end

local SLOTS = {
    EQUIP_TYPE_HEAD, EQUIP_TYPE_SHOULDERS, EQUIP_TYPE_CHEST, EQUIP_TYPE_HAND, EQUIP_TYPE_WAIST,
    EQUIP_TYPE_LEGS, EQUIP_TYPE_FEET, EQUIP_TYPE_NECK, EQUIP_TYPE_RING,
    EQUIP_TYPE_ONE_HAND, EQUIP_TYPE_TWO_HAND, EQUIP_TYPE_MAIN_HAND, EQUIP_TYPE_OFF_HAND,
}

local function FillAccounts()
    local keys = FIL.VisibleAccounts()
    local joined = table.concat(keys, "\1")
    if joined == accountsKey then return end
    accountsKey = joined
    local choices = {}
    for _, k in ipairs(keys) do choices[#choices + 1] = { name = ShortAccount(k), value = k } end
    Fill("Account", choices)
end

local function FillTraits()
    local choices, names = {}, {}
    for name in pairs(I.traitsSeen or {}) do choices[#choices + 1] = { name = name, value = name } end
    table.sort(choices, function(a, b) return a.name < b.name end)
    -- Refill only when the traits changed; refilling closed the open list after each pick
    for i, c in ipairs(choices) do names[i] = c.name end
    local joined = table.concat(names, "\1")
    if joined == traitsKey then return end
    traitsKey = joined
    Fill("Trait", choices)
end

-- Item type buttons: a click picks one type, Ctrl+click adds or takes away more
local function PaintTypes()
    local none = next(I.pickedTypes) == nil
    for cat, button in pairs(typeButtons) do
        local on = (cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL and none) or I.pickedTypes[cat]
        local icons = button.icons
        button:SetNormalTexture(on and icons.down or icons.up)
        button.light:SetHidden(not on)
    end
end

local function OnTypeClicked(cat)
    if cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL then
        I.pickedTypes = {}
    elseif IsControlKeyDown() then
        I.pickedTypes[cat] = (not I.pickedTypes[cat]) or nil
    else
        local only = I.pickedTypes[cat] and next(I.pickedTypes, next(I.pickedTypes)) == nil
        I.pickedTypes = only and {} or { [cat] = true }
    end
    PaintTypes()
    FIL.RefreshBrowser()
end

local function MakeTypeButtons()
    local holder = I.win:GetNamedChild("Types")
    local T = FIL.Theme
    local prev
    for _, cat in ipairs(TYPES) do
        local icons = ZO_ItemFilterUtils.GetItemTypeDisplayCategoryFilterIcons(cat)
        local b = LibFury.Make(holder:GetName() .. "Type" .. cat, holder, "Button", { OnClicked = function() OnTypeClicked(cat) end })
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
        local name = GetString("SI_ITEMTYPEDISPLAYCATEGORY", cat)
        T.Tip(b, cat == ITEM_TYPE_DISPLAY_CATEGORY_ALL and (GetString(SI_LIBFURY_W_ALL_TYPES)) or
            { title = name, text = zo_strformat(GetString(SI_FURYSINVENTORYLEDGER_CLICK_SHOW_ONLY_TYPE), name) })
        typeButtons[cat] = b
        prev = b
    end
    local hint = WINDOW_MANAGER:CreateControl(holder:GetName() .. "Hint", holder, CT_LABEL)
    hint:SetFont(FIL.Theme.Font(LibFury.FONT_14))
    T.Paint(hint, T.MUTED)
    hint:SetAnchor(LEFT, prev, RIGHT, 10, 0)
    hint:SetText(GetString(SI_FURYSINVENTORYLEDGER_CLICK_ONE_TYPE_CTRL_CLICK_ADD))
end

I.Picked, I.PickedNames, I.PaintPicker, I.Fill, I.MakePicker = Picked, PickedNames, PaintPicker, Fill, MakePicker
I.EnumChoices, I.QUALITY_ID, I.QUALITY_WORD, I.FillPlaces, I.SLOTS = EnumChoices, QUALITY_ID, QUALITY_WORD, FillPlaces, SLOTS
I.FillAccounts, I.FillTraits, I.PaintTypes, I.MakeTypeButtons = FillAccounts, FillTraits, PaintTypes, MakeTypeButtons
