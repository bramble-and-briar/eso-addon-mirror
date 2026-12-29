-- Startup.
local PGB = PixelGroupBuffs
local UPDATE_MS = 100

local function OnLoaded(_, addonName)
    if addonName ~= PGB.name then return end
    EVENT_MANAGER:UnregisterForEvent(PGB.name, EVENT_ADD_ON_LOADED)

    PGB.sv = ZO_SavedVars:NewAccountWide("PixelGroupBuffs_SV", 1, nil, PGB.DEFAULTS)
    for _, panel in ipairs(PGB.sv.panels) do
        panel.buff = PGB.RENAMED[panel.buff] or panel.buff
    end
    -- The old starting spot was underneath the settings menu.
    if PGB.sv.x == 2 and PGB.sv.y == 30 then PGB.sv.x = PGB.DEFAULTS.x end
    PGB.Panels:Create()
    PGB.Tracker:Start()
    PGB.CreateSettings()
    PGB.ApplySettings()

    local function Update() PGB.Panels:Update() end
    EVENT_MANAGER:RegisterForUpdate(PGB.name, UPDATE_MS, Update)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Update)
    EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_SCREEN_RESIZED, function() PGB.Panels:Refresh() end)
    EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_PLAYER_COMBAT_STATE, Update)

    SLASH_COMMANDS["/pgb"] = function()
        PGB.Panels:SetPreviewMode(PGB.Panels.previewMode == "always" and "menu" or "always")
    end
end

EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_ADD_ON_LOADED, OnLoaded)
