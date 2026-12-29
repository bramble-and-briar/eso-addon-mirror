-- The colors of an addon's helpers: Fury Night, or the game's own in the ESO theme.

local L = LibFury

-- The names of the colors, for the copies in T.HEX and T.RGB.
local KEYS = { "VOID", "PANEL", "STRIPE", "HOVER", "SELECT", "EDGE", "GLOW", "VIOLET", "BLUE",
               "TEXT", "SUB", "MUTED", "GOOD", "WARN", "ORANGE", "BAD", "GOLD" }

L.inner.AddPart(function(T, K)
    -- The theme this addon uses, read once while it loads.
    T.THEME = L:ThemeFor(K.MENU_NAME)
    T.ESO = T.THEME == "eso"

    T.VOID   = ZO_ColorDef:New("07060E")   -- page, input fields
    T.PANEL  = ZO_ColorDef:New("0F0E1F")   -- window background
    T.STRIPE = ZO_ColorDef:New("16142C")   -- every other row
    T.HOVER  = ZO_ColorDef:New("211D46")   -- row under the mouse
    T.SELECT = ZO_ColorDef:New("2D2566")   -- active tab, chosen row
    T.EDGE   = ZO_ColorDef:New("4A3D99")   -- frame and dividers
    T.GLOW   = ZO_ColorDef:New("1E1A44")   -- top of the title bar
    T.VIOLET = ZO_ColorDef:New("A08CFF")   -- accent
    T.BLUE   = ZO_ColorDef:New("5CC2FF")   -- column headers
    T.TEXT   = ZO_ColorDef:New("ECEAF8")   -- body text
    T.SUB    = ZO_ColorDef:New("B4B0D8")   -- secondary text
    T.MUTED  = ZO_ColorDef:New("8A86B0")   -- hints, notes
    T.GOOD   = ZO_ColorDef:New("5EE6A0")   -- fine, done
    T.WARN   = ZO_ColorDef:New("FFC857")   -- close to a limit
    T.ORANGE = ZO_ColorDef:New("FFA45C")   -- past a limit, action taken (between WARN and BAD)
    T.BAD    = ZO_ColorDef:New("FF6B86")   -- over a limit, failed
    T.GOLD   = ZO_ColorDef:New("F2C94C")   -- gold amounts only

    if T.ESO then
        -- ESO theme: the game's own colors. The game's text colors come straight from the game;
        -- the rest are dark, warm greys and the game's tan, so nothing is violet or blue.
        local function Game(color) return ZO_ColorDef:New(color:UnpackRGBA()) end
        T.VOID   = ZO_ColorDef:New("000000")
        T.PANEL  = ZO_ColorDef:New("0A0A08")
        T.STRIPE = ZO_ColorDef:New("1F1E18")   -- was 17160F, too close to the panel to see
        T.HOVER  = ZO_ColorDef:New("2A2820")
        T.SELECT = ZO_ColorDef:New("3B372A")
        T.EDGE   = ZO_ColorDef:New("5B5545")
        T.GLOW   = ZO_ColorDef:New("1A1814")
        T.VIOLET = Game(ZO_SELECTED_TEXT)        -- the accent: lines, the chosen row, the icon
        T.BLUE   = Game(ZO_SELECTED_TEXT)        -- headings
        T.TEXT   = Game(ZO_NORMAL_TEXT)
        T.SUB    = ZO_ColorDef:New("A9A68A")
        T.MUTED  = Game(ZO_DISABLED_TEXT)
        T.GOOD   = Game(ZO_SUCCEEDED_TEXT)
        T.WARN   = ZO_ColorDef:New("E6C35C")
        T.ORANGE = ZO_ColorDef:New("E0893A")
        T.BAD    = Game(ZO_ERROR_COLOR)
        T.GOLD   = ZO_ColorDef:New("E6C35C")
    end

    -- Each color as "RRGGBB", for |c color codes in text: "|c" .. T.HEX.VIOLET .. "text|r".
    T.HEX = {}
    for _, key in ipairs(KEYS) do
        T.HEX[key] = T[key]:ToHex()
    end

    T.TAG = "|c" .. T.HEX.VIOLET              -- chat prefix color

    -- The same colors as plain { r, g, b } lists, for code that keeps its colors that way.
    T.RGB = {}
    for _, key in ipairs(KEYS) do
        local r, g, b = T[key]:UnpackRGB()
        T.RGB[key] = { r, g, b }
    end

    -- Which version of the library this is (LibFury.LIB, the same number as its AddOnVersion).
    T.LIB = L.LIB
end)
