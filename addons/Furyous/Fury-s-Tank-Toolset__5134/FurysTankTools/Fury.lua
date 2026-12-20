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
    { "FurysTankTools_PageTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
    { "FurysTankTools_StartHereTitle", "$(ANTIQUE_FONT)|26|soft-shadow-thick", "TEXT" },
}
local ROW_LOOK = {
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
EVENT_MANAGER:RegisterForEvent("FurysTankToolsTheme", EVENT_ADD_ON_LOADED, function(_, name)
    if name ~= "FurysTankTools" then return end
    EVENT_MANAGER:UnregisterForEvent("FurysTankToolsTheme", EVENT_ADD_ON_LOADED)
    if not A.Theme.ESO then return end
    for _, s in ipairs(XML_LOOK) do Look(_G[s[1]], s[2], s[3]) end
end)
