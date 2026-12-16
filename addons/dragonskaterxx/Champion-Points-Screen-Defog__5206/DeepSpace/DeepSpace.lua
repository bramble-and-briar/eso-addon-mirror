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

local function OnAddOnLoaded(_, addonName)
    if addonName ~= ADDON_NAME then return end
    EVENT_MANAGER:UnregisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED)

    -- The screen builds its layers the first time it is opened.
    SecurePostHook(CHAMPION_PERKS, "OnDeferredInitialize", Apply)
    Apply()
end

EVENT_MANAGER:RegisterForEvent(ADDON_NAME, EVENT_ADD_ON_LOADED, OnAddOnLoaded)
