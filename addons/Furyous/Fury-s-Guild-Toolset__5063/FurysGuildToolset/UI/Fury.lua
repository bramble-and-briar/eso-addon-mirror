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
    { "FurysGuildToolset_AutoAlertBody", "$(ANTIQUE_FONT)|18|soft-shadow-thick", "TEXT" },
    { "FurysGuildToolset_DatePickerTitle", "$(ANTIQUE_FONT)|20|soft-shadow-thick", "TEXT" },
    { "FurysGuildToolset_EventsInputTitle", "$(ANTIQUE_FONT)|20|soft-shadow-thick", nil },
    { "FurysGuildToolset_EventsInputHint", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysGuildToolset_EventsInputTextBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysGuildToolset_EventsInputLineBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysGuildToolset_EventsMailTemplateTitle", "$(ANTIQUE_FONT)|20|soft-shadow-thick", nil },
    { "FurysGuildToolset_EventsMailRemindTitle", "$(ANTIQUE_FONT)|20|soft-shadow-thick", nil },
    { "FurysGuildToolset_RaffleShowSolid", nil, "PANEL" },
    { "FurysGuildToolset_RaffleShowTitle", "$(ANTIQUE_FONT)|30|soft-shadow-thick", "TEXT" },
    { "FurysGuildToolset_RaffleShowPrize", "$(ANTIQUE_FONT)|20|soft-shadow-thick", "SUB" },
    { "FurysGuildToolset_RaffleShowTag", "$(ANTIQUE_FONT)|16|soft-shadow-thick", "SUB" },
    { "FurysGuildToolset_RaffleShowBig", "$(ANTIQUE_FONT)|64|soft-shadow-thick", "GOLD" },
    { "FurysGuildToolset_RaffleShowSub", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysGuildToolset_RaffleShowMarks", "$(ANTIQUE_FONT)|18|soft-shadow-thick", "SUB" },
    { "FurysGuildToolset_RecruitBarText", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "TEXT" },
    { "FurysGuildToolset_RecruitBarAd", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "TEXT" },
    { "FurysGuildToolset_RecruitBarApps", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "TEXT" },
    { "FurysGuildToolset_RecruitBarRest", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "TEXT" },
    { "FurysGuildToolset_RemoveDialogTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "ORANGE" },
    { "FurysGuildToolset_RemoveDialogBody", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "TEXT" },
    { "FurysGuildToolset_RemoveDialogReasonLabel", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysGuildToolset_RemoveDialogReasonBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysGuildToolset_ReportTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", nil },
    { "FurysGuildToolset_ReportVersion", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "MUTED" },
    { "FurysGuildToolset_ReportSearchBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysGuildToolset_ReportSummary", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysGuildToolset_ExportTitle", "$(ANTIQUE_FONT)|20|soft-shadow-thick", nil },
    { "FurysGuildToolset_ExportHint", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysGuildToolset_ExportTextBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysGuildToolset_ExportPart", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
}
local ROW_LOOK = {
    FurysGuildToolset_ReportRow = {
        { "Stripe", nil, "STRIPE" },
        { "Selected", nil, "SELECT" },
        { "Highlight", nil, "HOVER" },
        { "Text", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    },
    FurysGuildToolset_ReportColumnRow = {
        { "Stripe", nil, "STRIPE" },
        { "Selected", nil, "SELECT" },
        { "Highlight", nil, "HOVER" },
        { "Col1", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col2", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col3", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col4", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col5", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col6", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col7", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col8", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col9", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col10", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col11", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Col12", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    },
}
local function Look(control, font, color)
    if not control then return end
    local T = A.Theme
    if font then control:SetFont(T.Font(font)) end
    if color then control:SetColor(T[color]:UnpackRGBA()) end
end
-- A row made from an XML template: call once when the row is made.
function A.ThemeRow(row, template)
    if not A.Theme.ESO or row.furyThemed then return end
    row.furyThemed = true
    for _, s in ipairs(ROW_LOOK[template] or {}) do Look(row:GetNamedChild(s[1]), s[2], s[3]) end
end
EVENT_MANAGER:RegisterForEvent("FurysGuildToolsetTheme", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "FurysGuildToolset" then return end
    EVENT_MANAGER:UnregisterForEvent("FurysGuildToolsetTheme", EVENT_ADD_ON_LOADED)
    if not A.Theme.ESO then return end
    for _, s in ipairs(XML_LOOK) do Look(_G[s[1]], s[2], s[3]) end
end)
