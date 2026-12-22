-- Fury's Inventory Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysInventoryLedger.Theme. Until 1.8.19 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysInventoryLedger
LibFury:New({
    addon    = A,
    chat     = "Inventory Toolset",
    menuName = "Fury's Inventory Toolset",
    icon     = "FurysInventoryLedger/Art/Icon.dds",
    open     = function() A.OpenSummary() end,
    settings = function() A.OpenSettings() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysInventoryLedgerBrowserTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysInventoryLedgerBrowserShowing", LibFury.FONT_15, "SUB" },
    { "FurysInventoryLedgerBrowserFindBgEdit", LibFury.FONT_18, nil },
    { "FurysInventoryLedgerBrowserSetOnlyLabel", LibFury.FONT_16, "SUB" },
    { "FurysInventoryLedgerBrowserWorth", LibFury.FONT_15, "TEXT" },
    { "FurysInventoryLedgerBrowserFooter", LibFury.FONT_15, "MUTED" },
    { "FurysInventoryLedgerWindowTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysInventoryLedgerWindowInfo", LibFury.FONT_18, "SUB" },
    { "FurysInventoryLedgerWindowEditBgEdit", LibFury.FONT_18, nil },
    { "FurysInventoryLedgerWindowPageLabel", LibFury.FONT_18_THICK, "VIOLET" },
    { "FurysInventoryLedger_StartHereTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysInventoryLedgerSummaryTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysInventoryLedgerSummaryFindBgEdit", LibFury.FONT_18, nil },
    { "FurysInventoryLedgerSummarySub", LibFury.FONT_18, "SUB" },
}
local ROW_LOOK = {
    FurysInventoryLedgerBrowserRow = {
        { "Count", LibFury.FONT_18, "TEXT" },
        { "Worth", LibFury.FONT_18, "TEXT" },
        { "Name", LibFury.FONT_17, nil },
        { "Where", LibFury.FONT_14, "MUTED" },
    },
}
-- 2026.12.21: LibFury does the ESO-theme restyle of the XML controls listed above.
A.ThemeRow = A.Theme.ThemeXml("FurysInventoryLedger", XML_LOOK, ROW_LOOK)
