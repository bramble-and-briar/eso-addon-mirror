-- Fury's Account Sync: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysAccountSync.Theme. Until 1.0.13 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysAccountSync
LibFury:New({
    addon    = A,
    chat     = "Account Sync",
    menuName = "Fury's Account Sync",
    icon     = "FurysAccountSync/Art/Icon.dds",
    open     = function() A.OpenWindow() end,
    settings = function() A.OpenSettings() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysAccountSync_StartHereTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysAccountSync_WindowTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysAccountSync_WindowSub", LibFury.FONT_18, "SUB" },
    { "FurysAccountSync_WindowReportBgEdit", LibFury.FONT_18, nil },
    { "FurysAccountSync_WindowBuildsHeader", LibFury.FONT_22_THICK, "TEXT" },
    { "FurysAccountSync_WindowBuildsHint", LibFury.FONT_16, "WARN" },
    { "FurysAccountSync_WindowBuildsNameBgEdit", LibFury.FONT_18, nil },
    { "FurysAccountSync_WindowBuildsPartsLabel", LibFury.FONT_18, "SUB" },
    { "FurysAccountSync_WindowBuildsTextBgEdit", LibFury.FONT_18, nil },
}
local ROW_LOOK = {
}
-- 2026.12.21: LibFury does the ESO-theme restyle of the XML controls listed above.
A.ThemeRow = A.Theme.ThemeXml("FurysAccountSync", XML_LOOK, ROW_LOOK)
