--[[
    ESO Addon Testing Gamepad Menus
    Applies configurable tints to Gamepad surfaces and restores native colors when disabled.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.GamepadMenus = ESOAddonTesting.GamepadMenus or {}

local MODULE_NAME = "ESOAddonTesting_GamepadMenus"
local hookedCompassFrame
local hookedSceneManager
local originalTextureColors = setmetatable({}, { __mode = "k" })
local originalNineSliceColors = setmetatable({}, { __mode = "k" })
local originalNpcDialogBackgrounds = setmetatable({}, { __mode = "k" })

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

-- Dialog instances are pooled and created from virtual templates. Hooking the
-- shared show function is more reliable than guessing global instance names.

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

local function IsTexture(control)
    return control
        and control.SetTexture
        and control.SetColor
        and control.GetColor
end

local function SetTint(texture, color)
    if not IsTexture(texture) then
        return
    end

    local original = originalTextureColors[texture]
    if not original then
        local r, g, b, a = texture:GetColor()
        original = { r or 1, g or 1, b or 1, a or 1 }
        originalTextureColors[texture] = original
    end

    if color then
        texture:SetColor(unpack(color))
    else
        texture:SetColor(unpack(original))
    end
end

-- Fixed Charcoal border at 78% opacity; the Actions background stays native.
local ACTION_MENU_BORDER_COLOR = { 0.22, 0.22, 0.22, 0.78 }

local function SetNpcDialogTint(texture, color)
    if not IsTexture(texture) then
        return
    end

    local original = originalNpcDialogBackgrounds[texture]
    if not original then
        local r, g, b, a = texture:GetColor()
        original =
        {
            color = { r or 1, g or 1, b or 1, a or 1 },
            alpha = texture.GetAlpha and texture:GetAlpha() or 1,
        }
        originalNpcDialogBackgrounds[texture] = original
    end

    if color then
        texture:SetColor(color[1], color[2], color[3], 1)
        if texture.SetAlpha then
            texture:SetAlpha(color[4] or 1)
        end
    else
        texture:SetColor(unpack(original.color))
        if texture.SetAlpha then
            texture:SetAlpha(original.alpha)
        end
    end
end

local function ApplyDivider(divider, color)
    if not divider then
        return
    end

    if IsTexture(divider) then
        SetTint(divider, color)
        return
    end

    SetTint(GetChild(divider, "Top"), color)
    SetTint(GetChild(divider, "Bottom"), color)
    SetTint(GetChild(divider, "Arrow"), color)
end

local function ApplyPanel(control, color, enabled, dividerColor)
    if not control then
        return
    end

    local nestedBackground = GetChild(control, "NestedBg")
    local panel = nestedBackground or control
    local background = IsTexture(control) and control or GetChild(panel, "Bg")
    local tint = enabled and color or nil
    local dividerTint = enabled and (dividerColor or color) or nil

    -- Only texture regions are tinted. Parent controls keep their native
    -- rendering and alpha, preventing opaque white panels when styling is off.
    SetTint(background, tint)

    ApplyDivider(GetChild(control, "LeftDivider"), dividerTint)
    ApplyDivider(GetChild(control, "RightDivider"), dividerTint)

    if nestedBackground then
        ApplyDivider(GetChild(nestedBackground, "LeftDivider"), dividerTint)
        ApplyDivider(GetChild(nestedBackground, "RightDivider"), dividerTint)
    end
end

local function ApplyNineSliceTint(control, color)
    if not control then
        return
    end

    local original = originalNineSliceColors[control]
    if not original and control.GetCenterColor and control.GetEdgeColor then
        local centerR, centerG, centerB, centerA = control:GetCenterColor()
        local edgeR, edgeG, edgeB, edgeA = control:GetEdgeColor()
        original = {
            center = { centerR or 1, centerG or 1, centerB or 1, centerA or 1 },
            edge = { edgeR or 1, edgeG or 1, edgeB or 1, edgeA or 1 },
        }
        originalNineSliceColors[control] = original
    end

    if color then
        if control.SetCenterColor then
            control:SetCenterColor(unpack(color))
        end
        if control.SetEdgeColor then
            control:SetEdgeColor(unpack(color))
        end
    elseif original then
        if control.SetCenterColor then
            control:SetCenterColor(unpack(original.center))
        end
        if control.SetEdgeColor then
            control:SetEdgeColor(unpack(original.edge))
        end
    end
end

local function ApplySharedBackgrounds(settings)
    for _, name in ipairs(BACKGROUND_NAMES) do
        ApplyPanel(_G[name], settings.backgroundColor, settings.enabled, settings.dividerColor)
    end
end

local function ApplyActionsMenu(dialog, settings)
    if not dialog or not ZO_GAMEPAD_INVENTORY_ACTION_DIALOG
        or not ESO_Dialogs
        or dialog.info ~= ESO_Dialogs[ZO_GAMEPAD_INVENTORY_ACTION_DIALOG] then
        return
    end

    local backgroundControl = GetChild(dialog, "Bg")
    local dividerParent = IsTexture(backgroundControl) and dialog or backgroundControl

    -- Some dialog templates place dividers beside a texture Bg; others place
    -- them inside a background container. Resolve each border independently.
    local leftDivider = GetChild(dividerParent, "LeftDivider")
    local rightDivider = GetChild(dividerParent, "RightDivider")

    if dividerParent ~= dialog then
        leftDivider = leftDivider or GetChild(dialog, "LeftDivider")
        rightDivider = rightDivider or GetChild(dialog, "RightDivider")
    end

    -- Never tint the Actions background itself; only its borders use charcoal.
    local borderColor = settings.enabled and ACTION_MENU_BORDER_COLOR or nil
    ApplyDivider(leftDivider, borderColor)
    ApplyDivider(rightDivider, borderColor)
end

local function ApplyActionsMenuSettings(settings)
    if ZO_GAMEPAD_INVENTORY_ACTION_DIALOG and ZO_Dialogs_FindDialog then
        ApplyActionsMenu(
            ZO_Dialogs_FindDialog(ZO_GAMEPAD_INVENTORY_ACTION_DIALOG),
            settings
        )
    end
end

local function ApplyNpcDialog(settings)
    -- The global BG control is only a container. Its inherited template
    -- creates the actual background texture as the child named "Bg".
    local backgroundContainer = _G["ZO_InteractWindow_GamepadBG"]
    local backgroundTexture = GetChild(backgroundContainer, "Bg")

    local color = settings.enabled and settings.npcDialogColor or nil
    SetNpcDialogTint(backgroundTexture, color)

    ApplyDivider(GetChild(backgroundContainer, "LeftDivider"), color)
    ApplyDivider(GetChild(backgroundContainer, "RightDivider"), color)
end

local function OnGenericDialogShown(dialog)
    if not dialog or not ESO_Dialogs or not ZO_GAMEPAD_INVENTORY_ACTION_DIALOG then
        return
    end

    -- ZO_GenericGamepadDialog_Show runs after dialog.info is assigned but
    -- before dialog.name is set, so identify the pooled Actions dialog by
    -- its registered dialog definition instead of looking it up by name.
    if dialog.info == ESO_Dialogs[ZO_GAMEPAD_INVENTORY_ACTION_DIALOG] then
        ApplyActionsMenu(dialog, GetSettings())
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
    ApplyNineSliceTint(
        deathRecapBackground,
        settings.enabled and settings.customPanelColor or nil
    )
end

local function ApplyBottomKeybindBar(settings)
    local backgroundTexture = _G["ZO_KeybindStripGamepadBackgroundTexture"]

    if not backgroundTexture then
        backgroundTexture = GetChild(
            _G["ZO_KeybindStripGamepadBackground"],
            "Texture"
        )
    end

    SetTint(backgroundTexture, settings.enabled and settings.keybindBarColor or nil)
end

local function ApplyCompassStyle(settings)
    local compass = _G["ZO_CompassFrame"]
    if not compass then
        return
    end

    local tint = settings.enabled and settings.compassColor or nil

    for _, name in ipairs({ "Center", "Left", "Right" }) do
        SetTint(GetChild(compass, name), tint)
    end
end

local function ApplyStyles()
    local settings = GetSettings()

    ApplySharedBackgrounds(settings)
    ApplyActionsMenuSettings(settings)
    ApplyNpcDialog(settings)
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

    -- Hook the generic dialog renderer after it applies the dialog info.
    -- The Actions dialog can then be identified before the manager assigns its name.
    if SecurePostHook and ZO_GenericGamepadDialog_Show
        and not ESOAddonTesting.GamepadMenus.genericDialogShowHooked then
        SecurePostHook("ZO_GenericGamepadDialog_Show", OnGenericDialogShown)
        ESOAddonTesting.GamepadMenus.genericDialogShowHooked = true
    end

    CALLBACK_MANAGER:RegisterCallback(
        "WorldMapInfo_Gamepad_Showing",
        function()
            zo_callLater(ApplyStyles, 0)
        end
    )

    ApplyStyles()
end
