local L = LibUser562
if not L then return end
L.parts = L.parts or {}
L.parts.kit = L.parts.kit or {}
local P = L.parts.kit
local Kit = P.Kit

--------------------------------------------------
-- Buttons
--------------------------------------------------
local BUTTONS = {
    A          = "KEY_GAMEPAD_BUTTON_1",
    B          = "KEY_GAMEPAD_BUTTON_2",
    X          = "KEY_GAMEPAD_BUTTON_3",
    Y          = "KEY_GAMEPAD_BUTTON_4",
    LB         = "KEY_GAMEPAD_LEFT_SHOULDER",
    RB         = "KEY_GAMEPAD_RIGHT_SHOULDER",
    LT         = "KEY_GAMEPAD_LEFT_TRIGGER",
    RT         = "KEY_GAMEPAD_RIGHT_TRIGGER",
    LS         = "KEY_GAMEPAD_LEFT_STICK",
    RS         = "KEY_GAMEPAD_RIGHT_STICK",
    START      = "KEY_GAMEPAD_START",
    BACK       = "KEY_GAMEPAD_BACK",
    UP         = "KEY_GAMEPAD_DPAD_UP",
    DOWN       = "KEY_GAMEPAD_DPAD_DOWN",
    LEFT       = "KEY_GAMEPAD_DPAD_LEFT",
    RIGHT      = "KEY_GAMEPAD_DPAD_RIGHT",
    HOLD_START = "KEY_GAMEPAD_START_HOLD",
    HOLD_X     = "KEY_GAMEPAD_BUTTON_3_HOLD",
    HOLD_Y     = "KEY_GAMEPAD_BUTTON_4_HOLD",
}

function L:ButtonIcon(name)
    local key = rawget(_G, BUTTONS[name] or "")
    if type(key) ~= "number" or type(ZO_Keybindings_GenerateIconKeyMarkup) ~= "function" then return "" end
    return ZO_Keybindings_GenerateIconKeyMarkup(key, 100) or ""
end

function L:ActionIcon(action, fallback)
    if type(ZO_Keybindings_GetHighestPriorityBindingStringFromAction) == "function" then
        local ok, text = pcall(ZO_Keybindings_GetHighestPriorityBindingStringFromAction, action,
            KEYBIND_TEXT_OPTIONS_FULL_NAME, KEYBIND_TEXTURE_OPTIONS_EMBED_MARKUP, true)
        if ok and type(text) == "string" and text ~= "" then return text end
    end
    return fallback and self:ButtonIcon(fallback) or ""
end

function L:StickIcon(right)
    local fn = right and GetGamepadRightStickScrollIcon or GetGamepadLeftStickSlideIcon
    if type(fn) == "function" then
        local ok, texture = pcall(fn)
        if ok and type(texture) == "string" and texture ~= "" then return zo_iconFormat(texture, "100%", "100%") end
    end
    return self:ButtonIcon(right and "RS" or "LS")
end

function Kit:Button(name)
    return L:ButtonIcon(name)
end

function Kit:ActionButton(action, fallback)
    return L:ActionIcon(action, fallback)
end

function Kit:Stick(right)
    return L:StickIcon(right)
end

--------------------------------------------------
-- Game Icons
--------------------------------------------------
local TEXTURES = {
    xp       = "EsoUI/Art/Icons/Icon_Experience.dds",
    crown    = "EsoUI/Art/UnitFrames/Gamepad/gp_Group_Leader.dds",
    mundus   = "EsoUI/Art/Icons/mapKey/mapKey_mundus.dds",
    riding   = "EsoUI/Art/Mounts/ridingSkill_ready.dds",
    veteran  = "EsoUI/Art/Campaign/Gamepad/gp_campaign_menuIcon_veterancy.dds",
    golden   = "EsoUI/Art/LFG/Gamepad/LFG_menuIcon_PromotionalEvents.dds",
    favorite = "EsoUI/Art/Collections/Favorite_StarOnly.dds",
    missing  = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_locked_set_piece.dds",
    learn    = "EsoUI/Art/Inventory/Gamepad/gp_inventory_icon_can_learn.dds",
}

local CURRENCIES = {
    gold    = "CURT_MONEY",
    ap      = "CURT_ALLIANCE_POINTS",
    telvar  = "CURT_TELVAR_STONES",
    crowns  = "CURT_CROWNS",
    tomes   = "CURT_TOME_POINTS",
}

local bagIcons = {}

local function FindInBag(test)
    if type(GetBagSize) ~= "function" then return nil end
    for slot = 0, GetBagSize(BAG_BACKPACK) - 1 do
        if test(slot) then
            local texture = GetItemInfo(BAG_BACKPACK, slot)
            if type(texture) == "string" and texture ~= "" then return texture end
        end
    end
    return nil
end

local function ItemTypeTest(...)
    local types = { ... }
    return function(slot)
        local itemType = GetItemType(BAG_BACKPACK, slot)
        for i = 1, #types do
            if types[i] and itemType == types[i] then return true end
        end
        return false
    end
end

local BAG_TESTS = {
    potion      = ItemTypeTest(ITEMTYPE_POTION),
    food        = ItemTypeTest(ITEMTYPE_FOOD),
    drink       = ItemTypeTest(ITEMTYPE_DRINK),
    crownrepair = ItemTypeTest(ITEMTYPE_CROWN_REPAIR),
    repairkit   = function(slot)
        if type(IsItemNonCrownRepairKit) == "function" then return IsItemNonCrownRepairKit(BAG_BACKPACK, slot) end
        return type(IsItemRepairKit) == "function" and IsItemRepairKit(BAG_BACKPACK, slot)
    end,
}

local function Texture(kind)
    if TEXTURES[kind] then return TEXTURES[kind] end
    if kind == "lead" and type(GetAntiquityLeadIcon) == "function" then return GetAntiquityLeadIcon() end
    if kind == "eye" and type(GetAntiquityScryingToolCollectibleId) == "function" then
        local id = GetAntiquityScryingToolCollectibleId()
        if id and id ~= 0 then return GetCollectibleIcon(id) end
        return nil
    end
    if kind == "soulgem" and type(GetSoulGemInfo) == "function" then
        local _, texture = GetSoulGemInfo(SOUL_GEM_TYPE_FILLED, GetUnitEffectiveLevel("player"), false)
        return texture
    end
    if kind == "ultimate" and type(GetSlotTexture) == "function" then
        local texture = GetSlotTexture(ACTION_BAR_ULTIMATE_SLOT_INDEX and (ACTION_BAR_ULTIMATE_SLOT_INDEX + 1) or 8)
        return texture
    end
    if BAG_TESTS[kind] then
        if not bagIcons[kind] then bagIcons[kind] = FindInBag(BAG_TESTS[kind]) end
        return bagIcons[kind]
    end
    return nil
end

local function CurrencyTexture(currency)
    local data = rawget(_G, "ZO_CURRENCIES_DATA")
    local entry = type(data) == "table" and data[currency]
    local texture = type(entry) == "table" and entry.keyboardTexture
    if type(texture) == "string" and texture ~= "" then return texture end
    return nil
end

function L:GameTexture(kind)
    local currency = rawget(_G, CURRENCIES[kind] or "")
    if type(currency) == "number" then return CurrencyTexture(currency) end
    local ok, texture = pcall(Texture, kind)
    if ok and type(texture) == "string" and texture ~= "" then return texture end
    return nil
end

function L:GameIcon(kind)
    local currency = rawget(_G, CURRENCIES[kind] or "")
    if type(currency) == "number" then
        local texture = CurrencyTexture(currency)
        if texture then return L:Icon(texture) end
        if type(ZO_Currency_GetPlatformFormattedCurrencyIcon) == "function" then
            local ok, icon = pcall(ZO_Currency_GetPlatformFormattedCurrencyIcon, currency)
            if ok and type(icon) == "string" and icon ~= "" then return icon .. " " end
        end
        return ""
    end
    local texture = L:GameTexture(kind)
    if not texture then return "" end
    return L:Icon(texture)
end

function Kit:GameTexture(kind)
    return L:GameTexture(kind)
end

function Kit:GameIcon(kind)
    return L:GameIcon(kind)
end
