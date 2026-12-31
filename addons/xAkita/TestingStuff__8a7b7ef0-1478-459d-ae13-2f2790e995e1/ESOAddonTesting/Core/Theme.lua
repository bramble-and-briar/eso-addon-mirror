--[[
    ESO Addon Testing Theme
    Defaults reproduce the current DarkMode 1.5.4 appearance.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.Theme = ESOAddonTesting.Theme or {}

local function GetNativeFillColor(powerType)
    local r, g, b, a = GetInterfaceColor(INTERFACE_COLOR_TYPE_POWER_END, powerType)
    return { r, g, b, a or 1 }
end

ESOAddonTesting.Theme.DEFAULTS =
{
    attributeBars =
    {
        healthFrameColor = { 0, 0, 0, 1 },
        healthBackgroundColor = { 0, 0, 0, 1 },
        healthFillColor = GetNativeFillColor(COMBAT_MECHANIC_FLAGS_HEALTH),
        healthShieldColorEnabled = false,
        healthShieldColor = { 0.5, 0.5, 1, 1 },
        magickaFrameColor = { 0, 0, 0, 1 },
        magickaBackgroundColor = { 0, 0, 0, 1 },
        magickaFillColor = GetNativeFillColor(COMBAT_MECHANIC_FLAGS_MAGICKA),
        staminaFrameColor = { 0, 0, 0, 1 },
        staminaBackgroundColor = { 0, 0, 0, 1 },
        staminaFillColor = GetNativeFillColor(COMBAT_MECHANIC_FLAGS_STAMINA),
        hideGloss = true,
        hideGradient = false,
        hidePowerEffect = true,
    },

    shieldEffects =
    {
        hideGloss = true,
    },

    menus =
    {
        enabled = true,
        backgroundColor = { 0.22, 0.22, 0.22, 0.78 },
        npcDialogColor = { 0.22, 0.22, 0.22, 0.78 },
        tooltipColor = { 0.22, 0.22, 0.22, 0.78 },
        mapLegendColor = { 0.22, 0.22, 0.22, 0.78 },
        customPanelColor = { 0.22, 0.22, 0.22, 0.78 },
        keybindBarColor = { 0.22, 0.22, 0.22, 0.78 },
        dividerColor = { 0.22, 0.22, 0.22, 0.78 },
        compassColor = { 0.22, 0.22, 0.22, 0.78 },
    },

    skillFrames =
    {
        enabled = true,
        activeColor = { 0.22, 0.22, 0.22, 0.78 },
        passiveColor = { 0.22, 0.22, 0.22, 0.78 },
    },

    buffDebuffFrames =
    {
        buffsEnabled = true,
        buffFrameColor = { 0.12, 0.12, 0.12, 1 },
        debuffsEnabled = true,
        debuffFrameColor = { 0.561, 0.114, 0.196, 1 },
    },

    brightnessWorkaround =
    {
        enabled = false,
    },
}
