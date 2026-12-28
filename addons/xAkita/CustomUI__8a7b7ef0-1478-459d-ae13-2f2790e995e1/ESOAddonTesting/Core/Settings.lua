--[[
    ESO Addon Testing Settings
    Console-compatible settings powered by LibHarvensAddonSettings.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.Settings = ESOAddonTesting.Settings or {}

local SETTINGS = ESOAddonTesting.Settings
local DEFAULTS = ESOAddonTesting.Theme.DEFAULTS
local PANEL_NAME = "ESO Addon Testing"

local function AddCheckbox(panel, library, label, section, key)
    panel:AddSetting({
        type = library.ST_CHECKBOX,
        label = label,
        getFunction = function()
            return SETTINGS.saved[section][key]
        end,
        setFunction = function(value)
            SETTINGS.saved[section][key] = value
            ESOAddonTesting.RefreshAll()
        end,
        default = DEFAULTS[section][key],
    })
end

local function AddColor(panel, library, label, section, key)
    panel:AddSetting({
        type = library.ST_COLOR,
        label = label,
        getFunction = function()
            local color = SETTINGS.saved[section][key]
            return color[1], color[2], color[3], color[4]
        end,
        setFunction = function(r, g, b, a)
            SETTINGS.saved[section][key] = { r, g, b, a }
            ESOAddonTesting.RefreshAll()
        end,
        default = DEFAULTS[section][key],
    })
end

local function AddSection(panel, library, label, description)
    panel:AddSetting({
        type = library.ST_SECTION,
        label = label,
    })

    if description then
        panel:AddSetting({
            type = library.ST_LABEL,
            label = description,
        })
    end
end

local function CreateSettingsPanel()
    local library = LibHarvensAddonSettings or LibVotans
    if not library or not library.AddAddon then
        d("|cFF5555ESO Addon Testing: LibHarvensAddonSettings is required.|r")
        return
    end

    local panel = library:AddAddon(PANEL_NAME, {
        allowDefaults = true,
        allowRefresh = true,
        defaultsFunction = function()
            ESOAddonTesting.RefreshAll()
        end,
    })

    AddSection(panel, library, "Attribute Bars",
        "Resource bar colors, overlays and shield effects.")
    AddCheckbox(panel, library, "Enable attribute styling", "attributeBars", "enabled")
    AddColor(panel, library, "Health overlay", "attributeBars", "healthOverlay")
    AddColor(panel, library, "Magicka overlay", "attributeBars", "magickaOverlay")
    AddColor(panel, library, "Stamina overlay", "attributeBars", "staminaOverlay")
    AddColor(panel, library, "Frame color", "attributeBars", "frameColor")
    AddColor(panel, library, "Background color", "attributeBars", "backgroundColor")
    AddCheckbox(panel, library, "Hide shield gloss", "shieldEffects", "hideGloss")

    AddSection(panel, library, "Menus and Panels",
        "Gamepad backgrounds, dividers and panels.")
    AddCheckbox(panel, library, "Enable menu styling", "menus", "enabled")
    AddColor(panel, library, "Standard backgrounds", "menus", "backgroundColor")
    AddColor(panel, library, "Dialog backgrounds", "menus", "dialogColor")
    AddColor(panel, library, "Tooltip backgrounds", "menus", "tooltipColor")
    AddColor(panel, library, "Map legend", "menus", "mapLegendColor")
    AddColor(panel, library, "Special panels", "menus", "customPanelColor")
    AddColor(panel, library, "Bottom keybind bar", "menus", "keybindBarColor")
    AddColor(panel, library, "Dividers", "menus", "dividerColor")
    AddColor(panel, library, "Compass frame", "menus", "compassColor")

    AddSection(panel, library, "Skill Frames",
        "Separate colors for active and passive skills.")
    AddCheckbox(panel, library, "Enable skill styling", "skillFrames", "enabled")
    AddColor(panel, library, "Active skill frame", "skillFrames", "activeColor")
    AddColor(panel, library, "Passive skill frame", "skillFrames", "passiveColor")

    AddSection(panel, library, "Buffs and Debuffs",
        "Configure buff and debuff borders independently.")
    AddCheckbox(panel, library, "Enable buff frames", "buffDebuffFrames", "buffsEnabled")
    AddColor(panel, library, "Buff border color", "buffDebuffFrames", "buffFrameColor")
    AddCheckbox(panel, library, "Enable debuff frames", "buffDebuffFrames", "debuffsEnabled")
    AddColor(panel, library, "Debuff border color", "buffDebuffFrames", "debuffFrameColor")
end

function SETTINGS.Initialize()
    SETTINGS.saved = ZO_SavedVars:NewAccountWide(
        "ESOAddonTestingSavedVariables",
        1,
        nil,
        DEFAULTS
    )

    CreateSettingsPanel()
end
