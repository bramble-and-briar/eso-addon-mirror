-- Super Sensitivity
-- Stretches the game's own controller sliders (Options > Camera) up to 3000%.
-- 100% is the fastest the game normally allows.
--
-- Consoles do not let add-ons call SetSetting, so this file never does. It only
-- changes the sliders' numbers and lets the game save the speed itself. Do not
-- put functions in the slider data: they would run as add-on code inside the
-- game's menu and bring the "private function" error back.

local NAME = "SuperSensitivity"

-- Every step is exactly 0.63 = 60%, so the game's two-decimal rounding never drifts.
local SLIDER = {
    minValue = 0.6299,           -- 60%; the hair below stops the game showing 299 for 300
    maxValue = 31.5,             -- 3000%
    showValueMin = 60,
    showValueMax = 3000,
    gamepadValueStepPercent = 100 / 49,
}

local function OnLoaded(_, addonName)
    if addonName ~= NAME then return end
    EVENT_MANAGER:UnregisterForEvent(NAME, EVENT_ADD_ON_LOADED)

    local panels = ZO_SharedOptions_SettingsData
    local camera = panels and panels[SETTING_PANEL_CAMERA]
    local sliders = camera and camera[SETTING_TYPE_GAMEPAD]
    if not sliders then return end

    for _, id in ipairs({ GAMEPAD_SETTING_CAMERA_SENSITIVITY_X, GAMEPAD_SETTING_CAMERA_SENSITIVITY_Y }) do
        local slider = sliders[id]
        if slider then
            for field, value in pairs(SLIDER) do
                slider[field] = value
            end
        end
    end
end

EVENT_MANAGER:RegisterForEvent(NAME, EVENT_ADD_ON_LOADED, OnLoaded)
