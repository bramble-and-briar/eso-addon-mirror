--[[
    Settings panel (LibAddonMenu-2.0). Controls are built from option descriptions.
]]

local RuESO = RuESO
local OPTION = RuESO.OPTION
local MODE = RuESO.MODE

local SettingsPanel = {}
RuESO.SettingsPanel = SettingsPanel

local PANEL_NAME = "RuESO"

local MODE_LABELS = {
    [MODE.RU] = "Только русский",
    [MODE.RUEN] = "Русский+английский",
    [MODE.ENRU] = "Английский+русский",
    [MODE.EN] = "Только английский",
}

local DATABASE_WARNING = "Требуется обновление базы."

local ALL_MODES = { MODE.RU, MODE.RUEN, MODE.ENRU, MODE.EN }
local SIMPLE_MODES = { MODE.RU, MODE.EN }

local function Labels(modes)
    local labels = {}
    for index, mode in ipairs(modes) do
        labels[index] = MODE_LABELS[mode]
    end
    return labels
end

---------------------------------------------------------------------------
-- Control builders
---------------------------------------------------------------------------

local function Header(name)
    return { type = "header", name = name }
end

-- Options that need the database are disabled until it is built.
local function OptionControl(controlType, key, name, tooltip, requiresDatabase)
    local function IsUnavailable()
        return requiresDatabase and not RuESO.Database:IsReady()
    end
    return {
        type = controlType,
        name = name,
        tooltip = tooltip,
        getFunc = function()
            return RuESO:GetOption(key)
        end,
        setFunc = function(value)
            RuESO:SetOption(key, value)
        end,
        default = RuESO:GetDefaultOption(key),
        disabled = IsUnavailable,
        warning = function()
            return IsUnavailable() and DATABASE_WARNING or nil
        end,
    }
end

local function ModeDropdown(key, name, tooltip, requiresDatabase, modes)
    modes = modes or ALL_MODES
    local control = OptionControl("dropdown", key, name, tooltip, requiresDatabase)
    control.choices = Labels(modes)
    control.choicesValues = modes
    return control
end

local function Checkbox(key, name, tooltip, requiresDatabase)
    return OptionControl("checkbox", key, name, tooltip, requiresDatabase)
end

local function BuildOptions()
    return {
        Header("Обновление базы названий"),
        {
            type = "button",
            name = "Обновить базу",
            tooltip = "Позволяет обновить базу названий.",
            func = function()
                RuESO.Database:Start()
            end,
            disabled = function()
                return RuESO.Database:IsUpdating()
            end,
        },

        Header("Оригинальные названия (разное)"),
        ModeDropdown(OPTION.NPC, "Имена персонажей", "Позволяет настроить язык отображения имен неигровых персонажей.", false),
        ModeDropdown(OPTION.LOCATIONS, "Названия локаций", "Позволяет настроить язык отображения названий локаций.", true),
        ModeDropdown(OPTION.CRAFT, "Названия наборов в ремесленных станках", "Позволяет настроить язык отображения названий наборов при наведении на ремесленные станки.", true),

        Header("Оригинальные названия (способности)"),
        ModeDropdown(OPTION.ABILITIES_MENU, "Способности (меню)", "Позволяет настроить язык отображения названий способностей в соответствующем разделе.", true, SIMPLE_MODES),
        ModeDropdown(OPTION.ABILITIES_TOOLTIP, "Способности (всплывающие окна)", "Позволяет настроить язык отображения названий способностей во всплывающих окнах.", true),
        ModeDropdown(OPTION.CHAMPION, "Система героя", "Позволяет настроить язык отображения названий способностей в разделе системы героя.", true),

        Header("Оригинальные названия (предметы)"),
        Checkbox(OPTION.ITEM_SEARCH, "Двуязычный поиск", "Позволяет использовать английские названия предметов во время поиска в инвентаре.", true),
        ModeDropdown(OPTION.ITEM_NAMES_LIST, "Предметы (меню)", "Позволяет настроить язык отображения названий предметов в инвентаре.", true),
        ModeDropdown(OPTION.ITEM_NAMES, "Предметы (всплывающие окна)", "Позволяет настроить язык отображения названий предметов во всплывающих окнах.", true),
        ModeDropdown(OPTION.ITEM_ENCHANTS, "Зачарования (всплывающие окна)", "Позволяет настроить язык отображения названий зачарований во всплывающих окнах.", true),
        ModeDropdown(OPTION.ITEM_TRAITS, "Особенности (всплывающие окна)", "Позволяет настроить язык отображения названий особенностей во всплывающих окнах.", true),
        ModeDropdown(OPTION.ITEM_SETS, "Наборы (всплывающие окна)", "Позволяет настроить язык отображения названий наборов во всплывающих окнах.", true),

        Header("Оригинальные названия (коллекция наборов)"),
        Checkbox(OPTION.COLLECTION_SEARCH, "Двуязычный поиск", "Позволяет использовать английские названия наборов во время поиска в меню коллекций.", true),
        ModeDropdown(OPTION.COLLECTION_SETS, "Наборы (меню)", "Позволяет настроить язык отображения названий наборов в меню коллекций.", true),
    }
end

function SettingsPanel:Initialize()
    local LAM = LibAddonMenu2

    self.panel = LAM:RegisterAddonPanel(PANEL_NAME, {
        type = "panel",
        name = RuESO.name,
        displayName = RuESO.name,
        author = RuESO.author,
        version = RuESO.version,
        website = RuESO.website,
        slashCommand = "/rueso",
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls(PANEL_NAME, BuildOptions())
end
