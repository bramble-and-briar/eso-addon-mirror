--[[
    ESO Addon Testing Gamepad Menus
    Applies configurable tints to Gamepad surfaces and re-applies them after fragments show.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.GamepadMenus = ESOAddonTesting.GamepadMenus or {}

local MODULE_NAME = "ESOAddonTesting_GamepadMenus"
local hookedCompassFrame
local hookedSceneManager
local WHITE = { 1, 1, 1, 1 }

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
    "LeftTooltipBg", "LeftTooltipDarkBg",
    "RightTooltipBg", "RightTooltipDarkBg",
    "MovableTooltipBg", "MovableTooltipDarkBg",
    "Quadrant3TooltipBg", "Quadrant3TooltipDarkBg",
    "Quadrant1TooltipBg", "Quadrant1TooltipDarkBg",
    "Quadrant_2_3_TooltipBg", "Quadrant_2_3_TooltipDarkBg",
}

local function GetSettings()
    return ESOAddonTesting.Settings.saved.menus
end

local function GetChild(control, name)
    if control and control.GetNamedChild then
        return control:GetNamedChild(name)
    end
end

local function SetTint(control, color)
    if control and control.SetColor then
        control:SetColor(unpack(color or WHITE))
    end
end

local function ApplyDivider(divider, color)
    if not divider then
        return
    end

    SetTint(divider, color)
    SetTint(GetChild(divider, "Top"), color)
    SetTint(GetChild(divider, "Bottom"), color)
end

local function ApplyPanel(control, color, enabled, dividerColor)
    if not control then
        return
    end

    local tint = enabled and color or WHITE
    local dividerTint = enabled and (dividerColor or color) or WHITE
    SetTint(control, tint)

    local nestedBackground = GetChild(control, "NestedBg")
    SetTint(nestedBackground, tint)

    local panel = nestedBackground or control
    SetTint(GetChild(panel, "Bg"), tint)

    ApplyDivider(GetChild(control, "LeftDivider"), dividerTint)
    ApplyDivider(GetChild(control, "RightDivider"), dividerTint)

    if nestedBackground then
        ApplyDivider(GetChild(nestedBackground, "LeftDivider"), dividerTint)
        ApplyDivider(GetChild(nestedBackground, "RightDivider"), dividerTint)
    end
end

local function ApplySharedBackgrounds(settings)
    for _, name in ipairs(BACKGROUND_NAMES) do
        ApplyPanel(_G[name], settings.backgroundColor, settings.enabled, settings.dividerColor)
    end
end

local function ApplyDialogs(settings)
    for _, name in ipairs(DIALOG_NAMES) do
        local dialog = _G[name]
        local background = GetChild(dialog, "Bg")
        ApplyPanel(background, settings.dialogColor, settings.enabled, settings.dividerColor)
        SetTint(GetChild(background, "BgDialog"), settings.enabled and settings.dialogColor or WHITE)
        ApplyDivider(GetChild(background, "RightDivider"), settings.enabled and settings.dividerColor or WHITE)
    end
end

local function ApplyTooltipBackgrounds(root, names, settings)
    if not root then
        return
    end

    for _, name in ipairs(names) do
        local background = GetChild(root, name)
        ApplyPanel(GetChild(background, "Bg"), settings.tooltipColor, settings.enabled, settings.dividerColor)
        ApplyPanel(GetChild(background, "Darkener"), settings.tooltipColor, settings.enabled, settings.dividerColor)
    end
end

local function ApplyTooltips(settings)
    ApplyTooltipBackgrounds(
        _G["ZO_GamepadDialogTooltipTopLevel"],
        { "LeftTooltipBg", "LeftTooltipDarkBg" },
        settings
    )

    ApplyTooltipBackgrounds(
        _G["ZO_GamepadTooltipTopLevel"],
        TOOLTIP_BACKGROUND_NAMES,
        settings
    )
end

local function ApplyMapLegend(settings)
    local mapKey = _G["ZO_WorldMapKey_Gamepad"]
    ApplyPanel(GetChild(mapKey, "Bg"), settings.mapLegendColor, settings.enabled, settings.dividerColor)

    -- The right-side map location tooltip owns a separate nested quadrant background.
    local mapTooltip = _G["ZO_MapLocationTooltipTopLevel_Gamepad"]
    ApplyPanel(GetChild(mapTooltip, "NestedBg"), settings.tooltipColor, settings.enabled, settings.dividerColor)
end

local function ApplyCustomPanels(settings)
    local lootPanel = _G["ZO_Gamepad_LootPickup"]
    ApplyPanel(GetChild(lootPanel, "Bg"), settings.customPanelColor, settings.enabled, settings.dividerColor)

    local housingPreview = _G["ZO_HousingPreviewDialog_Gamepad"]
    ApplyPanel(GetChild(housingPreview, "EdgeFrame"), settings.customPanelColor, settings.enabled, settings.dividerColor)

    local deathRecap = _G["ZO_DeathRecap"]
    local deathRecapBackground = GetChild(GetChild(deathRecap, "Bg"), "GamepadBackground")

    if deathRecapBackground then
        local tint = settings.enabled and settings.customPanelColor or WHITE

        if deathRecapBackground.SetCenterColor then
            deathRecapBackground:SetCenterColor(unpack(tint))
        end

        if deathRecapBackground.SetEdgeColor then
            deathRecapBackground:SetEdgeColor(unpack(tint))
        end
    end
end

local function ApplyBottomKeybindBar(settings)
    local backgroundTexture = _G["ZO_KeybindStripGamepadBackgroundTexture"]

    if not backgroundTexture then
        backgroundTexture = GetChild(
            _G["ZO_KeybindStripGamepadBackground"],
            "Texture"
        )
    end

    SetTint(backgroundTexture, settings.enabled and settings.keybindBarColor or WHITE)
end

local function ApplyCompassStyle(settings)
    local compass = _G["ZO_CompassFrame"]
    if not compass then
        return
    end

    local tint = settings.enabled and settings.compassColor or WHITE

    for _, name in ipairs({ "Center", "Left", "Right" }) do
        SetTint(GetChild(compass, name), tint)
    end
end

local function ApplyStyles()
    local settings = GetSettings()

    ApplySharedBackgrounds(settings)
    ApplyDialogs(settings)
    ApplyTooltips(settings)
    ApplyMapLegend(settings)
    ApplyCustomPanels(settings)
    ApplyBottomKeybindBar(settings)
    ApplyCompassStyle(settings)

    local compassFrame = _G["COMPASS_FRAME"]
    if compassFrame and compassFrame ~= hookedCompassFrame and SecurePostHook then
        SecurePostHook(compassFrame, "ApplyStyle", function()
            ApplyCompassStyle(GetSettings())
        end)
        hookedCompassFrame = compassFrame
    end
end

local function OnFragmentAdded(_, fragment)
    if fragment == GAMEPAD_NAV_QUADRANT_4_BACKGROUND_FRAGMENT then
        ApplyStyles()
    end
end

function ESOAddonTesting.GamepadMenus.Apply()
    ApplyStyles()
end

function ESOAddonTesting.GamepadMenus.Initialize()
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

    if SCENE_MANAGER and SecurePostHook and hookedSceneManager ~= SCENE_MANAGER then
        SecurePostHook(SCENE_MANAGER, "AddFragment", OnFragmentAdded)
        hookedSceneManager = SCENE_MANAGER
    end

    CALLBACK_MANAGER:RegisterCallback(
        "WorldMapInfo_Gamepad_Showing",
        function()
            zo_callLater(ApplyStyles, 0)
        end
    )

    ApplyStyles()
end
