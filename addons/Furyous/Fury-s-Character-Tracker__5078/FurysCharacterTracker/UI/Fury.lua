-- Fury's Character Tracker: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines,
-- settings pages, numbers and dates), as FurysCharacterTracker.Theme. Until 1.9.23 this addon carried its own
-- copy of that code (Theme.lua); now it comes from the library LibFury, the same for every Fury addon.

local A = FurysCharacterTracker
LibFury:New({
    addon    = A,
    chat     = "Character Tracker",
    menuName = "Fury's Character Tracker",
    icon     = "FurysCharacterTracker/Art/Icon.dds",
    open     = function() A.Window:Show() end,
    settings = function() A.Settings:Open() end,
})

-- 2026.12.19.04: in the ESO theme the maxed tile is light grey and "your pick" is the game's white,
-- so the board's legend and the guide line that name the colors say so.
if A.Theme.ESO and A.TEXT then
    local H = A.Theme.HEX
    A.TEXT.LEGEND = string.format(GetString(FURYSCHARACTERTRACKER_LEGEND_ESO), H.VIOLET, H.MUTED, H.BLUE, H.WARN)
    local old, new = GetString(FURYSCHARACTERTRACKER_VIOLET_TILE_MAXED_A_BAR_BEHIND), GetString(FURYSCHARACTERTRACKER_TILE_LINE_ESO)
    for _, def in ipairs(A.TEXT.START or {}) do
        for i, line in ipairs(def.lines or {}) do
            if line == old then def.lines[i] = new end
        end
    end
end

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysCharacterTracker_BragInnerLine", nil, "EDGE" },
    { "FurysCharacterTracker_BragTitle", "$(ANTIQUE_FONT)|30|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_BragSubtitle", "$(ANTIQUE_FONT)|18|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_BragCoverageTitle", "$(ANTIQUE_FONT)|18|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_BragFooter", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_BragFooterLeft", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_DetailsTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_DetailsSubtitle", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_TextTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_TextHint", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_TextEditBox", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    { "FurysCharacterTracker_TimersTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_TimersSubtitle", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_TimersSummary", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_TimersHeaderLine", nil, "EDGE" },
    { "FurysCharacterTracker_TimersLegend", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_WindowTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysCharacterTracker_WindowSubtitle", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_WindowViewsLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowSummary", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysCharacterTracker_WindowHeaderLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowTotalsLine", nil, "EDGE" },
    { "FurysCharacterTracker_WindowLegend", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
}
local ROW_LOOK = {
    FurysCharacterTracker_TimerRow = {
        { "Stripe", nil, "STRIPE" },
        { "Highlight", nil, "HOVER" },
        { "Name", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Craft", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Item", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Trait", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
        { "Left", "$(ANTIQUE_FONT)|18|soft-shadow-thick", nil },
        { "Ends", "$(ANTIQUE_FONT)|18|soft-shadow-thin", nil },
    },
    FurysCharacterTracker_Row = {
        { "Stripe", nil, "STRIPE" },
        { "Highlight", nil, "HOVER" },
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
EVENT_MANAGER:RegisterForEvent("FurysCharacterTrackerTheme", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "FurysCharacterTracker" then return end
    EVENT_MANAGER:UnregisterForEvent("FurysCharacterTrackerTheme", EVENT_ADD_ON_LOADED)
    if not A.Theme.ESO then return end
    for _, s in ipairs(XML_LOOK) do Look(_G[s[1]], s[2], s[3]) end
end)
