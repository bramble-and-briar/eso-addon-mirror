-- Deep Space
-- Black sky with small stars on the Champion Points screen, no fog or clouds.

local ADDON_NAME = "DeepSpace"

-- Set to false for a completely black sky with no added stars.
local SHOW_STARS = true

-- Fog and shading layers on the champion screen's canvas.
local CLOUD_LAYERS =
{
    "Clouds", "Smoke", "CloseClouds1", "CloseClouds2",
    "SkyCloud0", "SkyCloud1", "SkyCloud2", "SkyCloud3",
    "StarSpiral1", "StarSpiral2",    -- haze that drifts toward the camera
    "DarknessRing", "CenterInfoBG",  -- shading, not needed over black
}

local function Apply()
    local canvas = CHAMPION_PERKS.canvasControl
    if not canvas then return end

    for _, name in ipairs(CLOUD_LAYERS) do
        local layer = canvas:GetNamedChild(name)
        if layer then
            -- The game's scene graph calls SetHidden(layer.sceneHidden) when it
            -- redraws, so this flag is what keeps the layer hidden.
            layer.sceneHidden = true
            layer:SetHidden(true)
        end
    end

    local sky = canvas:GetNamedChild("Sky")
    if sky then
        sky:SetTexture("DeepSpace/starfield.dds")
        if not SHOW_STARS then
            sky:SetColor(0, 0, 0, 1)
        end
    end
end

-- Sharper figure art. Only files listed here are swapped; the game's own files
-- are never changed. Remove a line to go back to the original for that image.
local SHARPER =
{
    thief_normal = "DeepSpace/art/thief_normal.dds",
    thief_selected = "DeepSpace/art/thief_selected.dds",
    thief_insideconstellation = "DeepSpace/art/thief_insideconstellation.dds",
    mage_normal = "DeepSpace/art/mage_normal.dds",
    mage_selected = "DeepSpace/art/mage_selected.dds",
    mage_insideconstellation = "DeepSpace/art/mage_insideconstellation.dds",
    warrior_normal = "DeepSpace/art/warrior_normal.dds",
    warrior_selected = "DeepSpace/art/warrior_selected.dds",
    warrior_insideconstellation = "DeepSpace/art/warrior_insideconstellation.dds",
}

local TEXTURE_GETTERS =
{
    "GetBackgroundZoomedOutTexture",
    "GetBackgroundZoomedInTexture",
    "GetBackgroundSelectedZoomedOutTexture",
}

local function UseSharperArt()
    for _, method in ipairs(TEXTURE_GETTERS) do
        local original = ZO_ChampionDisciplineData[method]
        ZO_ChampionDisciplineData[method] = function(...)
            local path = original(...)
            local name = path:lower():match("([^/\\]+)%.dds$")
            return SHARPER[name] or path
        end
    end
end

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    UseSharperArt()

    -- The screen builds its layers the first time it is opened.
    SecurePostHook(CHAMPION_PERKS, "OnDeferredInitialize", Apply)
    Apply()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
