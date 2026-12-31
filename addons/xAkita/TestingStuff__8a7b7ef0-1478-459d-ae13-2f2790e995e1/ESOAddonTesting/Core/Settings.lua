--[[
    ESO Addon Testing Settings
    Console-compatible settings powered by LibHarvensAddonSettings.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.Settings = ESOAddonTesting.Settings or {}

local SETTINGS = ESOAddonTesting.Settings
local DEFAULTS = ESOAddonTesting.Theme.DEFAULTS
local PANEL_NAME = "ESO Addon Testing"

local function AddDivider(panel, library)
    panel:AddSetting({
        type = library.ST_LABEL,
        label = "--------------------",
    })
end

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
        AddDivider(panel, library)
    end
end

local function AddSubheading(panel, library, label)
    panel:AddSetting({
        type = library.ST_LABEL,
        label = label,
    })
    AddDivider(panel, library)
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
        "Customize the frame, background and fill colors of your health, magicka and stamina bars.")

    AddSubheading(panel, library, "Health")
    AddColor(panel, library, "Frame color", "attributeBars", "healthFrameColor")
    AddColor(panel, library, "Background color", "attributeBars", "healthBackgroundColor")
    AddColor(panel, library, "Fill color", "attributeBars", "healthFillColor")
    AddCheckbox(panel, library, "Enable custom Shield color", "attributeBars", "healthShieldColorEnabled")
    AddColor(panel, library, "Shield color", "attributeBars", "healthShieldColor")

    AddDivider(panel, library)
    AddSubheading(panel, library, "Magicka")
    AddColor(panel, library, "Frame color", "attributeBars", "magickaFrameColor")
    AddColor(panel, library, "Background color", "attributeBars", "magickaBackgroundColor")
    AddColor(panel, library, "Fill color", "attributeBars", "magickaFillColor")

    AddDivider(panel, library)
    AddSubheading(panel, library, "Stamina")
    AddColor(panel, library, "Frame color", "attributeBars", "staminaFrameColor")
    AddColor(panel, library, "Background color", "attributeBars", "staminaBackgroundColor")
    AddColor(panel, library, "Fill color", "attributeBars", "staminaFillColor")

    AddSection(panel, library, "Effects",
        "Customize visual effects on your attribute bars.")
    AddCheckbox(panel, library, "Hide Attribute Bar Gloss", "attributeBars", "hideGloss")
    AddCheckbox(panel, library, "Hide Attribute Bar Gradient", "attributeBars", "hideGradient")
    AddCheckbox(panel, library, "Hide Power Increase effect", "attributeBars", "hidePowerEffect")
    AddCheckbox(panel, library, "Hide shield gloss", "shieldEffects", "hideGloss")

    AddSection(panel, library, "Menu and Panels",
        "Customize the appearance of Gamepad menus, backgrounds, dividers and interface panels.")
    AddCheckbox(panel, library, "Enable menu styling", "menus", "enabled")
    AddDivider(panel, library)
    AddColor(panel, library, "Standard backgrounds", "menus", "backgroundColor")
    AddColor(panel, library, "NPC dialogue background", "menus", "npcDialogColor")
    AddColor(panel, library, "Tooltip backgrounds", "menus", "tooltipColor")
    AddColor(panel, library, "Map legend", "menus", "mapLegendColor")
    AddColor(panel, library, "Special panels", "menus", "customPanelColor")
    AddColor(panel, library, "Bottom keybind bar", "menus", "keybindBarColor")
    AddColor(panel, library, "Dividers", "menus", "dividerColor")
    AddColor(panel, library, "Compass frame", "menus", "compassColor")

    AddSection(panel, library, "Skill Frames",
        "Customize the appearance of active and passive skill frames.")
    AddCheckbox(panel, library, "Enable skill styling", "skillFrames", "enabled")
    AddDivider(panel, library)
    AddColor(panel, library, "Active skill frame", "skillFrames", "activeColor")
    AddColor(panel, library, "Passive skill frame", "skillFrames", "passiveColor")

    AddSection(panel, library, "Buffs and Debuffs",
        "Customize buff and debuff frame visibility and border colors.")
    AddCheckbox(panel, library, "Enable buff frames", "buffDebuffFrames", "buffsEnabled")
    AddDivider(panel, library)
    AddColor(panel, library, "Buff border color", "buffDebuffFrames", "buffFrameColor")
    AddCheckbox(panel, library, "Enable debuff frames", "buffDebuffFrames", "debuffsEnabled")
    AddColor(panel, library, "Debuff border color", "buffDebuffFrames", "debuffFrameColor")

    AddSection(panel, library, "Brightness Bug Workaround",
        "Save your preferred brightness in this addon and apply it once after login.")
    AddCheckbox(panel, library, "Enable Brightness Bug Workaround", "brightnessWorkaround", "enabled")
    panel:AddSetting({
        type = library.ST_BUTTON,
        label = "Save Current Brightness",
        buttonText = "Save Current Brightness",
        clickHandler = function()
            ESOAddonTesting.Brightness.SaveCurrent()
        end,
    })
    panel:AddSetting({
        type = library.ST_LABEL,
        label = function()
            return ESOAddonTesting.Brightness.GetSavedBrightnessLabel()
        end,
    })
end

local function CopyColor(color)
    return { color[1], color[2], color[3], color[4] or 1 }
end

local function MigrateMenuSettings()
    local menus = SETTINGS.saved.menus
    if not menus then return end

    -- Legacy dialog and Actions background colors are no longer used.
    menus.dialogColor = nil
    menus.actionMenuColor = nil
end

local function MergeDefaults(target, defaults)
    for key, defaultValue in pairs(defaults) do
        if type(defaultValue) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            MergeDefaults(target[key], defaultValue)
        elseif target[key] == nil then
            target[key] = defaultValue
        end
    end
end

local function MigrateAttributeBarSettings()
    local settings = SETTINGS.saved.attributeBars
    if not settings then return end

    if settings.frameColor then
        settings.healthFrameColor = settings.healthFrameColor or CopyColor(settings.frameColor)
        settings.magickaFrameColor = settings.magickaFrameColor or CopyColor(settings.frameColor)
        settings.staminaFrameColor = settings.staminaFrameColor or CopyColor(settings.frameColor)
    end

    if settings.backgroundColor then
        settings.healthBackgroundColor = settings.healthBackgroundColor or CopyColor(settings.backgroundColor)
        settings.magickaBackgroundColor = settings.magickaBackgroundColor or CopyColor(settings.backgroundColor)
        settings.staminaBackgroundColor = settings.staminaBackgroundColor or CopyColor(settings.backgroundColor)
    end

    local previousFillDefaults =
    {
        healthFillColor = { 0.78, 0.12, 0.12, 1 },
        magickaFillColor = { 0.22, 0.42, 0.92, 1 },
        staminaFillColor = { 0.30, 0.72, 0.20, 1 },
    }

    for key, oldColor in pairs(previousFillDefaults) do
        local savedColor = settings[key]
        if savedColor and savedColor[1] == oldColor[1]
            and savedColor[2] == oldColor[2]
            and savedColor[3] == oldColor[3]
            and (savedColor[4] or 1) == oldColor[4] then
            settings[key] = CopyColor(DEFAULTS.attributeBars[key])
        end
    end
end

function SETTINGS.Initialize()
    SETTINGS.saved = ZO_SavedVars:NewAccountWide(
        "ESOAddonTestingSavedVariables",
        1,
        nil,
        DEFAULTS
    )

    MigrateAttributeBarSettings()
    MigrateMenuSettings()
    MergeDefaults(SETTINGS.saved, DEFAULTS)
    CreateSettingsPanel()
end
