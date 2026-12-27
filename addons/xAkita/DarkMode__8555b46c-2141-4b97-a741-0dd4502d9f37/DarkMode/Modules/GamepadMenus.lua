--[[
    DarkMode Gamepad Menus
    Applies the shared charcoal theme to Gamepad navigation panels,
    tooltips, map legend, dialogs, custom panels and the bottom keybind bar.
]]

DarkMode = DarkMode or {}
DarkMode.GamepadMenus = DarkMode.GamepadMenus or {}

local MODULE_NAME = "DarkMode_GamepadMenus"

local BACKGROUND_NAMES =
{
    "ZO_SharedGamepadNavQuadrant_1_Background",
    "ZO_SharedGamepadNavQuadrant_2_Background",
    "ZO_SharedGamepadNavQuadrant_3_Background",
    "ZO_RightArrowGamepadNavQuadrant_3_Background",
    "ZO_SharedGamepadNavQuadrant_4_Background",
    "ZO_SharedGamepadNavQuadrant_1_2_Background",
    "ZO_SharedGamepadNavQuadrant_1_2_3_Background",
    "ZO_SharedGamepadNavQuadrant_2_3_Background",
    "ZO_SharedGamepadNavQuadrant_2_3_4_Background",
    "ZO_SharedGamepadNavQuadrant_1_2_3_4_Background",
}

local DIALOG_NAMES =
{
    "ZO_GamepadDialogBase",
    "ZO_GamepadDialogPara",
    "ZO_GamepadDialogCool",
    "ZO_GamepadDialogCentered",
    "ZO_GamepadDialogStaticList",
    "ZO_GamepadDialogItemSlider",
}

local TOOLTIP_BACKGROUND_NAMES =
{
    "LeftTooltipBg",
    "LeftTooltipDarkBg",
    "RightTooltipBg",
    "RightTooltipDarkBg",
    "MovableTooltipBg",
    "MovableTooltipDarkBg",
    "Quadrant3TooltipBg",
    "Quadrant3TooltipDarkBg",
    "Quadrant1TooltipBg",
    "Quadrant1TooltipDarkBg",
    "Quadrant_2_3_TooltipBg",
    "Quadrant_2_3_TooltipDarkBg",
}

local function GetChild(control, name)
    if control and control.GetNamedChild then
        return control:GetNamedChild(name)
    end
end

local function SetTint(control)
    if control and control.SetColor then
        control:SetColor(unpack(DarkMode.Theme.MENU_PANEL_TINT))
    end
end

local function ApplyDivider(divider)
    if not divider then
        return
    end

    SetTint(divider)
    SetTint(GetChild(divider, "Top"))
    SetTint(GetChild(divider, "Bottom"))
end

local function ApplyPanel(control)
    if not control then
        return
    end

    local nestedBackground = GetChild(control, "NestedBg")
    SetTint(nestedBackground)

    local panel = nestedBackground or control
    SetTint(GetChild(panel, "Bg"))

    ApplyDivider(GetChild(control, "LeftDivider"))
    ApplyDivider(GetChild(control, "RightDivider"))

    if nestedBackground then
        ApplyDivider(GetChild(nestedBackground, "LeftDivider"))
        ApplyDivider(GetChild(nestedBackground, "RightDivider"))
    end
end

local function ApplySharedBackgrounds()
    for _, name in ipairs(BACKGROUND_NAMES) do
        ApplyPanel(_G[name])
    end
end

local function ApplyDialogs()
    for _, name in ipairs(DIALOG_NAMES) do
        local dialog = _G[name]
        local background = GetChild(dialog, "Bg")

        ApplyPanel(background)
        SetTint(GetChild(background, "BgDialog"))
        ApplyDivider(GetChild(background, "RightDivider"))
    end
end

local function ApplyTooltipBackgrounds(root, names)
    if not root then
        return
    end

    for _, name in ipairs(names) do
        local background = GetChild(root, name)

        ApplyPanel(GetChild(background, "Bg"))
        ApplyPanel(GetChild(background, "Darkener"))
    end
end

local function ApplyTooltips()
    ApplyTooltipBackgrounds(
        _G["ZO_GamepadDialogTooltipTopLevel"],
        {
            "LeftTooltipBg",
            "LeftTooltipDarkBg",
        }
    )

    ApplyTooltipBackgrounds(
        _G["ZO_GamepadTooltipTopLevel"],
        TOOLTIP_BACKGROUND_NAMES
    )
end

local function ApplyMapLegend()
    local mapKey = _G["ZO_WorldMapKey_Gamepad"]
    ApplyPanel(GetChild(mapKey, "Bg"))
end

local function ApplyCustomPanels()
    local lootPanel = _G["ZO_Gamepad_LootPickup"]
    ApplyPanel(GetChild(lootPanel, "Bg"))

    local housingPreview = _G["ZO_HousingPreviewDialog_Gamepad"]
    ApplyPanel(GetChild(housingPreview, "EdgeFrame"))

    local deathRecap = _G["ZO_DeathRecap"]
    local deathRecapBackground = GetChild(GetChild(deathRecap, "Bg"), "GamepadBackground")

    if deathRecapBackground then
        if deathRecapBackground.SetCenterColor then
            deathRecapBackground:SetCenterColor(unpack(DarkMode.Theme.MENU_PANEL_TINT))
        end

        if deathRecapBackground.SetEdgeColor then
            deathRecapBackground:SetEdgeColor(unpack(DarkMode.Theme.MENU_PANEL_TINT))
        end
    end
end

local function ApplyBottomKeybindBar()
    local backgroundTexture = _G["ZO_KeybindStripGamepadBackgroundTexture"]

    if not backgroundTexture then
        backgroundTexture = GetChild(
            _G["ZO_KeybindStripGamepadBackground"],
            "Texture"
        )
    end

    SetTint(backgroundTexture)
end

local function ApplyStyles()
    ApplySharedBackgrounds()
    ApplyDialogs()
    ApplyTooltips()
    ApplyMapLegend()
    ApplyCustomPanels()
    ApplyBottomKeybindBar()
end

function DarkMode.GamepadMenus.Initialize()
    EVENT_MANAGER:RegisterForEvent(
        MODULE_NAME,
        EVENT_PLAYER_ACTIVATED,
        ApplyStyles
    )

    EVENT_MANAGER:RegisterForEvent(
        MODULE_NAME,
        EVENT_GAMEPAD_PREFERRED_MODE_CHANGED,
        ApplyStyles
    )

    ApplyStyles()
end
