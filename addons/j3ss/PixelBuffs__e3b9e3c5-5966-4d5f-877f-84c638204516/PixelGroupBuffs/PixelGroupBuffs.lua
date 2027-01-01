-- Startup.
local PGB = PixelGroupBuffs
local UPDATE_MS = 100

-- Runs part of the add-on. If it ever fails, the add-on switches itself off
-- and notes why, instead of showing the same error over and over.
local function Safely(run)
    if PGB.problem then return end
    local ok, message = pcall(run)
    if ok then return end
    PGB.problem = tostring(message)
    EVENT_MANAGER:UnregisterForUpdate(PGB.name)
    EVENT_MANAGER:UnregisterForUpdate(PGB.name .. "Frame")
    if PGB.Panels.root then PGB.Panels.root:SetHidden(true) end
end

local function OnLoaded(_, addonName)
    if addonName ~= PGB.name then return end
    EVENT_MANAGER:UnregisterForEvent(PGB.name, EVENT_ADD_ON_LOADED)

    PGB.LoadSettings()
    -- The old starting spot was underneath the settings menu.
    if PGB.sv.x == 2 and PGB.sv.y == 30 then PGB.sv.x = PGB.DEFAULTS.x end
    PGB.Panels:Create()
    PGB.Tracker:Start()
    PGB.Build:Start()
    PGB.CreateSettings()
    PGB.ApplySettings()

    local function Update()
        Safely(function()
            PGB.Build:Update(GetFrameTimeSeconds())
            PGB.Panels:Update()
        end)
    end
    EVENT_MANAGER:RegisterForUpdate(PGB.name, UPDATE_MS, Update)
    SCENE_MANAGER:RegisterCallback("SceneStateChanged", Update)
    -- Every frame, but only to slide bars that are on screen.
    local function Frame()
        local now = GetFrameTimeSeconds()
        PGB.Move:Frame(now)
        PGB.Effects:Frame(now)
    end
    EVENT_MANAGER:RegisterForUpdate(PGB.name .. "Frame", 0, function() Safely(Frame) end)
    EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_SCREEN_RESIZED, function() Safely(function() PGB.Panels:Refresh() end) end)
    EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_PLAYER_COMBAT_STATE, Update)

    SLASH_COMMANDS["/pgb"] = function()
        PGB.Panels:SetPreviewMode(PGB.Panels.previewMode == "always" and "menu" or "always")
    end
end

EVENT_MANAGER:RegisterForEvent(PGB.name, EVENT_ADD_ON_LOADED, OnLoaded)
