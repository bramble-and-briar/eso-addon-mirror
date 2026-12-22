-- Fury's Tank Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysTankTools.Theme. Until 1.0.31 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysTankTools
LibFury:New({
    addon    = A,
    chat     = "Tank Toolset",
    menuName = "Fury's Tank Toolset",
    icon     = "FurysTankTools/Art/Icon.dds",
    open     = function() A.ShowPage() end,
    settings = function() A.OpenSettings() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysTankTools_PageTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysTankTools_StartHereTitle", LibFury.FONT_26_THICK, "TEXT" },
}
local ROW_LOOK = {
}
-- 2026.12.21: LibFury does the ESO-theme restyle of the XML controls listed above.
A.ThemeRow = A.Theme.ThemeXml("FurysTankTools", XML_LOOK, ROW_LOOK)
