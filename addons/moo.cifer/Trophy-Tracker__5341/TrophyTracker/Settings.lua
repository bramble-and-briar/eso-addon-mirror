local TT = TrophyTracker

local FONTS = {  -- fonts that ship with the game
    { name = "Default",      path = "$(BOLD_FONT)" },
    { name = "Default Thin", path = "$(MEDIUM_FONT)" },
    { name = "Gamepad",      path = "$(GAMEPAD_MEDIUM_FONT)" },
    { name = "Antique",      path = "$(ANTIQUE_FONT)" },
    { name = "Handwritten",  path = "$(HANDWRITTEN_FONT)" },
    { name = "Stone Tablet", path = "$(STONE_TABLET_FONT)" },
}

TT.MIN_FONT_SIZE = 14
TT.MAX_FONT_SIZE = 28

TT.DEFAULT_SETTINGS = {
    font = "Default",
    fontSize = 18,
    colors = {
        achievement = "FFFFFF",
        unlocked = "FFD700",
        missing = ZO_SECOND_CONTRAST_TEXT:ToHex(),  -- the game's usual list colour
        collected = "5FD35F",
    },
}

function TT.GetFont(size)
    local path = FONTS[1].path
    for _, font in ipairs(FONTS) do
        if font.name == TT.sv.settings.font then path = font.path end
    end
    return string.format("%s|%d|soft-shadow-thick", path, size)
end

function TT.GetColor(key)
    return ZO_ColorDef:New(TT.sv.settings.colors[key])
end

---------------------------------------------------------------------------
-- Settings menu. LibAddonMenu is optional: without it, the tracker still
-- works and simply uses the saved or default appearance.
---------------------------------------------------------------------------
local panel

local function ColorOption(key, name)
    return {
        type = "colorpicker",
        name = name,
        getFunc = function() return TT.GetColor(key):UnpackRGB() end,
        setFunc = function(r, g, b)
            TT.sv.settings.colors[key] = ZO_ColorDef:New(r, g, b):ToHex()
            TT.ApplySettings()
        end,
        default = ZO_ColorDef:New(TT.DEFAULT_SETTINGS.colors[key]),
    }
end

function TT.InitializeSettingsMenu()
    local LAM = LibAddonMenu2
    if not LAM then return end

    local fontNames = {}
    for i, font in ipairs(FONTS) do fontNames[i] = font.name end

    panel = LAM:RegisterAddonPanel("TrophyTrackerOptions", {
        type = "panel",
        name = "Trophy Tracker",
        version = TT.version,
        registerForRefresh = true,
        registerForDefaults = true,
    })
    LAM:RegisterOptionControls("TrophyTrackerOptions", {
        { type = "description", text = "Open the tracker with /trophies. The Defaults button below resets the appearance only, never your counts." },
        { type = "header", name = "Text" },
        {
            type = "dropdown",
            name = "Font",
            choices = fontNames,
            getFunc = function() return TT.sv.settings.font end,
            setFunc = function(value) TT.sv.settings.font = value TT.ApplySettings() end,
            default = TT.DEFAULT_SETTINGS.font,
        },
        {
            type = "slider",
            name = "Font size",
            tooltip = "The window resizes to fit. If a size would be too wide for your screen, the largest one that fits is used.",
            min = TT.MIN_FONT_SIZE,
            max = TT.MAX_FONT_SIZE,
            step = 1,
            getFunc = function() return TT.sv.settings.fontSize end,
            setFunc = function(value) TT.sv.settings.fontSize = value TT.ApplySettings() end,
            default = TT.DEFAULT_SETTINGS.fontSize,
        },
        { type = "header", name = "Colors" },
        ColorOption("achievement", "Achievement in progress"),
        ColorOption("unlocked", "Achievement unlocked"),
        ColorOption("missing", "Trophy not collected"),
        ColorOption("collected", "Trophy collected"),
        { type = "header", name = "Data" },
        {
            type = "button",
            name = "Reset counters",
            tooltip = "Erases every kill and drop count for this account on this server.",
            isDangerous = true,
            warning = "This erases every kill and drop count and can't be undone. Your achievements aren't affected.",
            func = function() TT.ResetCounts() end,
        },
    })
end

function TT.OpenSettings()
    if panel then
        LibAddonMenu2:OpenToPanel(panel)
    else
        TT.Print("The settings menu needs the LibAddonMenu-2.0 add-on.")
    end
end
