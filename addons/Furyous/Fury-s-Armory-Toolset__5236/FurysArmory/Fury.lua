-- Fury's Armory Toolset: its set of LibFury's shared helpers (the Fury Night look, pop-ups, chat lines),
-- as FurysArmory.Theme.

local A = FurysArmory
LibFury:New({
    addon    = A,
    chat     = "Armory",
    menuName = "Fury's Armory Toolset",
    icon     = "EsoUI/Art/Armory/newBuild_Icon.dds",
    open     = function() if A.IsOn() then A.ToggleWindow() else A.OpenSettings() end end,
    settings = function() A.OpenSettings() end,
})

-- 2026.12.19: the ESO theme for the controls made in XML. T.Window does the window backdrops; this gives
-- the other XML labels, text boxes and lines the game font and colors (Fury's theme keeps the XML look).
local XML_LOOK = {
    { "FurysArmoryBankTitle", "$(ANTIQUE_FONT)|22|soft-shadow-thick", "TEXT" },
    { "FurysArmoryBankDetail", "$(ANTIQUE_FONT)|14|soft-shadow-thin", "SUB" },
    { "FurysArmoryChecklistTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysArmoryChecklistTarget", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysArmoryCopyTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysArmoryCopyHint", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysArmoryHubTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysArmoryLinesTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysArmorySetEditTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysArmoryGroupEditTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysArmorySetupTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysArmorySetupIntro", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    { "FurysArmoryWaitTitle", "$(ANTIQUE_FONT)|24|soft-shadow-thick", "TEXT" },
    { "FurysArmoryWaitText", "$(ANTIQUE_FONT)|17|soft-shadow-thin", "SUB" },
    { "FurysArmoryWaitCount", "$(ANTIQUE_FONT)|30|soft-shadow-thick", "WARN" },
    { "FurysArmoryWindowTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysArmoryWindowBase", "$(ANTIQUE_FONT)|17|soft-shadow-thin", "SUB" },
    { "FurysArmoryWindowFooter", "$(ANTIQUE_FONT)|15|soft-shadow-thin", "MUTED" },
}
local ROW_LOOK = {
    FurysArmoryBankRow = {
        { "Pick", nil, "SELECT", 1 },
        { "Where", "$(ANTIQUE_FONT)|14|soft-shadow-thin", "SUB" },
        { "Name", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "TEXT" },
    },
    FurysArmoryBankGroup = {
        { "Name", "$(ANTIQUE_FONT)|15|soft-shadow-thick", "BLUE" },
        { "Line", nil, "BLUE", 0.35 },
    },
    FurysArmorySetRow = {
        { "Pick", nil, "SELECT", 1 },
        { "Name", "$(ANTIQUE_FONT)|17|soft-shadow-thin", "TEXT" },
        { "Loc", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
        { "Where", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    },
    FurysArmoryRow = {
        { "Fav", nil, "GOLD", 0.12 },
        { "Pick", nil, "SELECT", 1 },
        { "Name", "$(ANTIQUE_FONT)|17|soft-shadow-thin", "TEXT" },
        { "Class", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
        { "Base", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
        { "Saved", "$(ANTIQUE_FONT)|16|soft-shadow-thin", "SUB" },
    },
    FurysArmoryGroup = {
        { "Name", "$(ANTIQUE_FONT)|17|soft-shadow-thick", "BLUE" },
        { "Hint", "$(ANTIQUE_FONT)|14|soft-shadow-thin", "MUTED" },
        { "Line", nil, "BLUE", 0.35 },
    },
}
-- 2026.12.20.02 (Voracity: the small window's lists showed empty rows and gaps in the ESO theme):
-- the alpha comes from the lists above (the XML alpha of see-through textures; 1 for the rest),
-- not from control:GetColor(), which is not safe on a texture. An error there stopped the row's
-- setup before its text was set, so new rows stayed blank until they were reused.
local function Look(control, font, color, alpha)
    if not control then return end
    local T = A.Theme
    if font then control:SetFont(T.Font(font)) end
    if color then
        local r, g, b = T[color]:UnpackRGB()
        control:SetColor(r, g, b, alpha or 1)
    end
end
-- A row made from an XML template: call once when the row is made.
function A.ThemeRow(row, template)
    if not A.Theme.ESO or row.furyThemed then return end
    row.furyThemed = true
    for _, s in ipairs(ROW_LOOK[template] or {}) do Look(row:GetNamedChild(s[1]), s[2], s[3], s[4]) end
end
EVENT_MANAGER:RegisterForEvent("FurysArmoryTheme", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "FurysArmory" then return end
    EVENT_MANAGER:UnregisterForEvent("FurysArmoryTheme", EVENT_ADD_ON_LOADED)
    if not A.Theme.ESO then return end
    for _, s in ipairs(XML_LOOK) do Look(_G[s[1]], s[2], s[3]) end
end)
