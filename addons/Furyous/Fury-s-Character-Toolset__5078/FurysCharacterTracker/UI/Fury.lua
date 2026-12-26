-- Fury's Character Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysCharacterTracker.Theme. Until 1.9.23 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysCharacterTracker
LibFury:New({
    addon    = A,
    chat     = "Character Toolset",
    menuName = "Fury's Character Toolset",
    icon     = "FurysCharacterTracker/Art/Icon.dds",
    open     = function() A.Window:Show() end,
    settings = function() A.Settings:Open() end,
})

-- In the ESO theme the maxed tile is light grey and "your pick" is the game's white, so the board's
-- legend and the guide line that name the colors say so.
if A.Theme.ESO and A.TEXT then
    local H = A.Theme.HEX
    A.TEXT.LEGEND = string.format(GetString(SI_FURYSCHARACTERTRACKER_LEGEND_ESO), H.VIOLET, H.MUTED, H.BLUE, H.WARN)
    local old, new = GetString(SI_FURYSCHARACTERTRACKER_VIOLET_TILE_MAXED_A_BAR_BEHIND), GetString(SI_FURYSCHARACTERTRACKER_TILE_LINE_ESO)
    for _, def in ipairs(A.TEXT.START or {}) do
        for i, line in ipairs(def.lines or {}) do   -- lean-ok: swaps a text wherever it stands, searches for nothing
            if line == old then def.lines[i] = new end
        end
    end
end

-- The ESO theme for the controls made in XML. T.Window does the window backdrops; this gives the other
-- XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysCharacterTracker_BragInnerLine", nil, "EDGE" },
    { "FurysCharacterTracker_BragTitle", LibFury.FONT_30_THICK, "TEXT" },
    { "FurysCharacterTracker_BragSubtitle", LibFury.FONT_18, "SUB" },
    { "FurysCharacterTracker_BragCoverageTitle", LibFury.FONT_18_THICK, "TEXT" },
    { "FurysCharacterTracker_BragFooter", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_BragFooterLeft", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_DetailsTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysCharacterTracker_DetailsSubtitle", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_TextTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysCharacterTracker_TextHint", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_TextEditBox", LibFury.FONT_18, nil },
    { "FurysCharacterTracker_TimersTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysCharacterTracker_TimersSubtitle", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_TimersSummary", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_TimersHeaderLine", nil, "EDGE" },
    { "FurysCharacterTracker_TimersLegend", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_WindowTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysCharacterTracker_WindowSubtitle", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_WindowViewsLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowSummary", LibFury.FONT_16, "SUB" },
    { "FurysCharacterTracker_WindowHeaderLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowTotalsLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowLegend", LibFury.FONT_16, "SUB" },
}
local ROW_LOOK = {
    FurysCharacterTracker_TimerRow = {
        { "Stripe", nil, "STRIPE" },
        { "Highlight", nil, "HOVER" },
        { "Name", LibFury.FONT_18, nil },
        { "Craft", LibFury.FONT_18, nil },
        { "Item", LibFury.FONT_18, nil },
        { "Trait", LibFury.FONT_18, nil },
        { "Left", LibFury.FONT_18_THICK, nil },
        { "Ends", LibFury.FONT_18, nil },
    },
    FurysCharacterTracker_Row = {
        { "Stripe", nil, "STRIPE" },
        { "Highlight", nil, "HOVER" },
    },
}
-- LibFury does the ESO-theme restyle of the XML controls listed above.
A.ThemeRow = A.Theme.ThemeXml("FurysCharacterTracker", XML_LOOK, ROW_LOOK)
