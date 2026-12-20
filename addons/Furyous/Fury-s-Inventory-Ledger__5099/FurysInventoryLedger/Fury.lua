-- Fury's Inventory Ledger: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysInventoryLedger.Theme. Until 1.8.19 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysInventoryLedger
LibFury:New({
    addon    = A,
    chat     = "Inventory Ledger",
    menuName = "Fury's Inventory Ledger",
    icon     = "FurysInventoryLedger/Art/Icon.dds",
    open     = function() A.OpenSummary() end,
    settings = function() A.OpenSettings() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysInventoryLedgerBrowserTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysInventoryLedgerBrowserShowing", "$(ANTIQUE_FONT)|15|soft-shadow-thin", "SUB" },
    { "FurysInventoryLedgerBrowserFindBgEdit", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysInventoryLedgerBrowserSetOnlyLabel", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysInventoryLedgerBrowserWorth", "$(ANTIQUE_FONT)|15|soft-shadow-thin", "TEXT" },
    { "FurysInventoryLedgerBrowserFooter", "$(ANTIQUE_FONT)|15|soft-shadow-thin", "MUTED" },
    { "FurysInventoryLedgerWindowTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysInventoryLedgerWindowInfo", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "SUB" },
    { "FurysInventoryLedgerWindowEditBgEdit", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysInventoryLedgerWindowPageLabel", "$(ANTIQUE_FONT)|18|soft-shadow-thick", "VIOLET" },
    { "FurysInventoryLedger_StartHereTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysInventoryLedgerSummaryTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysInventoryLedgerSummaryFindBgEdit", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysInventoryLedgerSummarySub", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "SUB" },
}
local ROW_LOOK = {
    FurysInventoryLedgerBrowserRow = {
        { "Count", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "TEXT" },
        { "Worth", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "TEXT" },
        { "Name", "$(ANTIQUE_FONT)|17|soft-shadow-thin", nil },
        { "Where", "$(ANTIQUE_FONT)|14|soft-shadow-thin", "MUTED" },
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
EVENT_MANAGER:RegisterForEvent("FurysInventoryLedgerTheme", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "FurysInventoryLedger" then return end
    EVENT_MANAGER:UnregisterForEvent("FurysInventoryLedgerTheme", EVENT_ADD_ON_LOADED)
    if not A.Theme.ESO then return end
    for _, s in ipairs(XML_LOOK) do Look(_G[s[1]], s[2], s[3]) end
end)
