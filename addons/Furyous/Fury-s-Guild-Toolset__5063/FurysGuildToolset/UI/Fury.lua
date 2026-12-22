-- Fury's Guild Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysGuildToolset.Theme. Until 1.34.76 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysGuildToolset
LibFury:New({
    addon    = A,
    chat     = "Guild Toolset",
    menuName = "Fury's Guild Toolset",
    icon     = "FurysGuildToolset/Art/Icon.dds",
    open     = function() A.Report:Show() end,
    settings = function() A.Settings:Open() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysGuildToolset_AutoAlertBar", nil, "BAD" },
    { "FurysGuildToolset_AutoAlertTitle", "$(ANTIQUE_FONT)|36|soft-shadow-thick", "ORANGE" },
    { "FurysGuildToolset_AutoAlertBody", LibFury.FONT_18_THICK, "TEXT" },
    { "FurysGuildToolset_DatePickerTitle", LibFury.FONT_20_THICK, "TEXT" },
    { "FurysGuildToolset_EventsInputTitle", LibFury.FONT_20_THICK, nil },
    { "FurysGuildToolset_EventsInputHint", LibFury.FONT_16, "SUB" },
    { "FurysGuildToolset_EventsInputTextBox", LibFury.FONT_18, nil },
    { "FurysGuildToolset_EventsInputLineBox", LibFury.FONT_18, nil },
    { "FurysGuildToolset_EventsMailTemplateTitle", LibFury.FONT_20_THICK, nil },
    { "FurysGuildToolset_EventsMailRemindTitle", LibFury.FONT_20_THICK, nil },
    { "FurysGuildToolset_RaffleShowSolid", nil, "PANEL" },
    { "FurysGuildToolset_RaffleShowTitle", LibFury.FONT_30_THICK, "TEXT" },
    { "FurysGuildToolset_RaffleShowPrize", LibFury.FONT_20_THICK, "SUB" },
    { "FurysGuildToolset_RaffleShowTag", LibFury.FONT_16_THICK, "SUB" },
    { "FurysGuildToolset_RaffleShowBig", "$(ANTIQUE_FONT)|64|soft-shadow-thick", "GOLD" },
    { "FurysGuildToolset_RaffleShowSub", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysGuildToolset_RaffleShowMarks", LibFury.FONT_18_THICK, "SUB" },
    { "FurysGuildToolset_RecruitBarText", LibFury.FONT_16, "TEXT" },
    { "FurysGuildToolset_RecruitBarAd", LibFury.FONT_16, "TEXT" },
    { "FurysGuildToolset_RecruitBarApps", LibFury.FONT_16, "TEXT" },
    { "FurysGuildToolset_RecruitBarRest", LibFury.FONT_16, "TEXT" },
    { "FurysGuildToolset_RemoveDialogTitle", LibFury.FONT_24_THICK, "ORANGE" },
    { "FurysGuildToolset_RemoveDialogBody", LibFury.FONT_18, "TEXT" },
    { "FurysGuildToolset_RemoveDialogReasonLabel", LibFury.FONT_16, "SUB" },
    { "FurysGuildToolset_RemoveDialogReasonBox", LibFury.FONT_18, nil },
    { "FurysGuildToolset_ReportTitle", LibFury.FONT_24_THICK, nil },
    { "FurysGuildToolset_ReportVersion", LibFury.FONT_16, "MUTED" },
    { "FurysGuildToolset_ReportSearchBox", LibFury.FONT_18, nil },
    { "FurysGuildToolset_ReportSummary", LibFury.FONT_16, "SUB" },
    { "FurysGuildToolset_ExportTitle", LibFury.FONT_20_THICK, nil },
    { "FurysGuildToolset_ExportHint", LibFury.FONT_16, "SUB" },
    { "FurysGuildToolset_ExportTextBox", LibFury.FONT_18, nil },
    { "FurysGuildToolset_ExportPart", LibFury.FONT_18, nil },
}
local ROW_LOOK = {
    FurysGuildToolset_ReportRow = {
        { "Stripe", nil, "STRIPE" },
        { "Selected", nil, "SELECT" },
        { "Highlight", nil, "HOVER" },
        { "Text", LibFury.FONT_18, nil },
    },
    FurysGuildToolset_ReportColumnRow = {
        { "Stripe", nil, "STRIPE" },
        { "Selected", nil, "SELECT" },
        { "Highlight", nil, "HOVER" },
        { "Col1", LibFury.FONT_18, nil },
        { "Col2", LibFury.FONT_18, nil },
        { "Col3", LibFury.FONT_18, nil },
        { "Col4", LibFury.FONT_18, nil },
        { "Col5", LibFury.FONT_18, nil },
        { "Col6", LibFury.FONT_18, nil },
        { "Col7", LibFury.FONT_18, nil },
        { "Col8", LibFury.FONT_18, nil },
        { "Col9", LibFury.FONT_18, nil },
        { "Col10", LibFury.FONT_18, nil },
        { "Col11", LibFury.FONT_18, nil },
        { "Col12", LibFury.FONT_18, nil },
    },
}
-- 2026.12.21: LibFury does the ESO-theme restyle of the XML controls listed above.
A.ThemeRow = A.Theme.ThemeXml("FurysGuildToolset", XML_LOOK, ROW_LOOK)
