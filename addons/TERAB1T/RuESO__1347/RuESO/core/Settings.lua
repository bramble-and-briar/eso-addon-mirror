--[[
    Settings: defaults, saved variables, migration from older versions
    and a single entry point for changing options.
]]

local RuESO = RuESO
local MODE = RuESO.MODE

local SV_NAME = "RuEsoVariables"
local SV_VERSION = 1 -- do not change: a new version wipes saved settings

-- Option keys are kept unchanged for compatibility with saved settings.
RuESO.OPTION = {
    NPC = "ShowNPC",
    LOCATIONS = "ShowLocations",
    CRAFT = "ShowCraft",
    ABILITIES_MENU = "ShowAbilitiesMenu",
    ABILITIES_TOOLTIP = "ShowAbilitiesTooltip",
    CHAMPION = "ShowChampionTooltip",
    ITEM_NAMES = "ShowItemsNamesTooltip",
    ITEM_ENCHANTS = "ShowItemsEnchantsTooltip",
    ITEM_TRAITS = "ShowItemsTraitsTooltip",
    ITEM_SETS = "ShowItemsSetsTooltip",
    ITEM_NAMES_LIST = "ShowItemsNamesMenu",
    ITEM_SEARCH = "EnglishSearchItems",
    COLLECTION_SEARCH = "EnglishSearch",
    COLLECTION_SETS = "ShowCollectionsSetsMenu",
}
local OPTION = RuESO.OPTION

local function NewDataTable()
    return {
        SchemaVersion = 0,
        ApiVersion = 0,
        AddonVersion = "",
        Abilities = {},
        Items = {},
        Sets = {},
        SetsNames = {},
        Traits = {},
        Potions = {},
        Locations = {},
        Parts = {},
        Prefixes = {},
        Affixes = {},
        EnchantPrefixes = {},
    }
end
RuESO.NewDataTable = NewDataTable

local DEFAULTS = {
    Anchor = { BOTTOMRIGHT, BOTTOMRIGHT, 0, 7 },
    IsUpdateNeeded = true, -- whether to show the database update prompt
    [OPTION.NPC] = MODE.RU,
    [OPTION.LOCATIONS] = MODE.RU,
    [OPTION.CRAFT] = MODE.RU,
    [OPTION.ABILITIES_MENU] = MODE.RU,
    [OPTION.ABILITIES_TOOLTIP] = MODE.RU,
    [OPTION.CHAMPION] = MODE.RU,
    [OPTION.ITEM_NAMES] = MODE.RU,
    [OPTION.ITEM_ENCHANTS] = MODE.RU,
    [OPTION.ITEM_TRAITS] = MODE.RU,
    [OPTION.ITEM_SETS] = MODE.RU,
    [OPTION.ITEM_NAMES_LIST] = MODE.RU,
    [OPTION.ITEM_SEARCH] = true,
    [OPTION.COLLECTION_SEARCH] = true,
    [OPTION.COLLECTION_SETS] = MODE.RU,
    Data = NewDataTable(),
}

local CHARACTER_DEFAULTS = {
    IsFirstLaunch = true,
}

local VALID_MODES = {
    [MODE.RU] = true,
    [MODE.RUEN] = true,
    [MODE.ENRU] = true,
    [MODE.EN] = true,
}

-- Keys left over from previous versions.
local OBSOLETE_KEYS = { "enDump", "ruDump", "success", "ShowTributeCards" }
local OBSOLETE_DATA_KEYS = { "CraftAbilities", "TributeCards", "Enchants" }

local function Migrate(sv)
    for _, key in ipairs(OBSOLETE_KEYS) do
        sv[key] = nil
    end

    if type(sv.Data) ~= "table" then
        sv.Data = NewDataTable()
    end
    for _, key in ipairs(OBSOLETE_DATA_KEYS) do
        sv.Data[key] = nil
    end

    -- Corrupted or outdated mode values are reset to defaults.
    for _, key in pairs(OPTION) do
        local default = DEFAULTS[key]
        if type(default) == "string" and not VALID_MODES[sv[key]] then
            sv[key] = default
        elseif type(default) == "boolean" and type(sv[key]) ~= "boolean" then
            sv[key] = default
        end
    end

    if type(sv.Anchor) ~= "table" or #sv.Anchor < 4 then
        sv.Anchor = ZO_ShallowTableCopy(DEFAULTS.Anchor)
    end
end

function RuESO:InitializeSettings()
    self.sv = ZO_SavedVars:NewAccountWide(SV_NAME, SV_VERSION, nil, DEFAULTS)
    self.svCharacter = ZO_SavedVars:New(SV_NAME, SV_VERSION, nil, CHARACTER_DEFAULTS)
    Migrate(self.sv)
end

---------------------------------------------------------------------------
-- Option access
---------------------------------------------------------------------------

function RuESO:GetOption(key)
    return self.sv[key]
end

function RuESO:GetDefaultOption(key)
    return DEFAULTS[key]
end

local optionCallbacks = {}

-- Subscribes to an option change: callback(key, newValue, oldValue).
function RuESO:OnOptionChanged(key, callback)
    local list = optionCallbacks[key]
    if not list then
        list = {}
        optionCallbacks[key] = list
    end
    list[#list + 1] = callback
end

function RuESO:SetOption(key, value)
    local oldValue = self.sv[key]
    if oldValue == value then
        return
    end
    self.sv[key] = value

    local list = optionCallbacks[key]
    if list then
        for _, callback in ipairs(list) do
            callback(key, value, oldValue)
        end
    end
end
