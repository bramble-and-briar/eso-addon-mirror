local L = LibUser562
if not (L and L.IsSupported()) then return end
L.parts = L.parts or {}
L.parts.window = L.parts.window or {}
local P = L.parts.window
local SCENE_PREFIX = P.SCENE_PREFIX
local EnsureShared = P.EnsureShared
local BuildPanelCategories = P.BuildPanelCategories
local CreateScene = P.CreateScene
local Panel = P.Panel

--------------------------------------------------
-- API
--------------------------------------------------
L.panels = L.panels or {}
L.panelList = L.panelList or {}

function L:RegisterSettings(menuData)
    if type(menuData) ~= "table" then return nil end
    local name = menuData.name
    if type(name) ~= "string" or name == "" then return nil end
    if L.panels[name] then return L.panels[name] end

    EnsureShared()

    local panel = setmetatable({
        name = name,
        menu = menuData,
        SCENE_NAME = SCENE_PREFIX .. name,
        categoryIndex = 1,
    }, Panel)
    BuildPanelCategories(panel)
    CreateScene(panel)

    L.panels[name] = panel
    L.panelList[#L.panelList + 1] = panel
    if L.PlaceInMenu then L.PlaceInMenu(panel) end
    return panel
end
