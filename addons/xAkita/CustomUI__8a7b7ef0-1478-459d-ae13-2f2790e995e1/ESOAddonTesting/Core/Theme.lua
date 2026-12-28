--[[
    ESO Addon Testing Theme
    Defaults reproduce the current DarkMode 1.5.3 appearance.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.Theme = ESOAddonTesting.Theme or {}

ESOAddonTesting.Theme.DEFAULTS =
{
    attributeBars =
    {
        enabled = true,
        healthOverlay = { 0, 0, 0, 0.20 },
        magickaOverlay = { 0, 0, 0, 0.20 },
        staminaOverlay = { 0, 0, 0, 0.25 },
        frameColor = { 0, 0, 0, 1 },
        backgroundColor = { 0, 0, 0, 1 },
    },

    shieldEffects =
    {
        hideGloss = true,
    },

    menus =
    {
        enabled = true,
        backgroundColor = { 0.22, 0.22, 0.22, 0.78 },
        dialogColor = { 0.22, 0.22, 0.22, 0.78 },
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
}
