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
    { "FurysArmoryBankTitle", LibFury.FONT_22_THICK, "TEXT" },
    { "FurysArmoryBankDetail", LibFury.FONT_14, "SUB" },
    { "FurysArmoryChecklistTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysArmoryChecklistTarget", LibFury.FONT_16, "SUB" },
    { "FurysArmoryCopyTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysArmoryCopyHint", LibFury.FONT_16, "SUB" },
    { "FurysArmoryHubTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysArmoryLinesTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysArmorySetEditTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysArmoryGroupEditTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysArmorySetupTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysArmorySetupIntro", LibFury.FONT_16, "SUB" },
    { "FurysArmoryWaitTitle", LibFury.FONT_24_THICK, "TEXT" },
    { "FurysArmoryWaitText", LibFury.FONT_17, "SUB" },
    { "FurysArmoryWaitCount", LibFury.FONT_30_THICK, "WARN" },
    { "FurysArmoryWindowTitle", LibFury.FONT_26_THICK, "TEXT" },
    { "FurysArmoryWindowBase", LibFury.FONT_17, "SUB" },
    { "FurysArmoryWindowFooter", LibFury.FONT_15, "MUTED" },
}
local ROW_LOOK = {
    FurysArmoryBankRow = {
        { "Pick", nil, "SELECT", 1 },
        { "Where", LibFury.FONT_14, "SUB" },
        { "Name", LibFury.FONT_16, "TEXT" },
    },
    FurysArmoryBankGroup = {
        { "Name", LibFury.FONT_15_THICK, "BLUE" },
        { "Line", nil, "BLUE", 0.35 },
    },
    FurysArmorySetRow = {
        { "Pick", nil, "SELECT", 1 },
        { "Name", LibFury.FONT_17, "TEXT" },
        { "Loc", LibFury.FONT_16, "SUB" },
        { "Where", LibFury.FONT_16, "SUB" },
    },
    FurysArmoryRow = {
        { "Fav", nil, "GOLD", 0.12 },
        { "Pick", nil, "SELECT", 1 },
        { "Name", LibFury.FONT_17, "TEXT" },
        { "Class", LibFury.FONT_16, "SUB" },
        { "Base", LibFury.FONT_16, "SUB" },
        { "Saved", LibFury.FONT_16, "SUB" },
    },
    FurysArmoryGroup = {
        { "Name", LibFury.FONT_17_THICK, "BLUE" },
        { "Hint", LibFury.FONT_14, "MUTED" },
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
-- 2026.12.21: LibFury does the ESO-theme restyle of the XML controls above, with this addon's own Look.
A.ThemeRow = A.Theme.ThemeXml("FurysArmory", XML_LOOK, ROW_LOOK, Look)
