--[[
    ESO Addon Testing Brightness Workaround
    Applies the target saved in this addon's account-wide settings through ESO's graphics-setting API.
]]

ESOAddonTesting = ESOAddonTesting or {}
ESOAddonTesting.Brightness = ESOAddonTesting.Brightness or {}

local BRIGHTNESS = ESOAddonTesting.Brightness
local activatedThisSession = false

local GAMMA_SETTING_TYPE = SETTING_TYPE_GRAPHICS
local GAMMA_SETTING_ID = GRAPHICS_SETTING_GAMMA_ADJUSTMENT

local function PrintStatus(message, color)
    d(string.format("|c%sESO Addon Testing: %s|r", color or "66CC66", message))
end

local function GetWorkaroundSettings()
    return ESOAddonTesting.Settings.saved.brightnessWorkaround
end

local function ReadLiveBrightness()
    if not GetSetting then
        return nil
    end

    local success, value = pcall(
        GetSetting,
        GAMMA_SETTING_TYPE,
        GAMMA_SETTING_ID
    )

    if not success then
        return nil
    end

    return tonumber(value)
end

function BRIGHTNESS.GetSavedBrightnessLabel()
    local value = tonumber(GetWorkaroundSettings().savedBrightness)
    if value == nil then
        return "Saved brightness: Not saved"
    end

    return string.format("Saved brightness: %g", value)
end

function BRIGHTNESS.SaveCurrent()
    local value = ReadLiveBrightness()
    if value == nil then
        PrintStatus(
            "ERROR: Could not read the current graphics gamma setting.",
            "FF5555"
        )
        return
    end

    GetWorkaroundSettings().savedBrightness = value
    PrintStatus(string.format(
        "Brightness saved in addon settings: %g.",
        value
    ))
end

local function RestoreSavedBrightness()
    -- The addon's SavedVariables value is always the target.
    -- ESO's graphics setting is read only to compare and verify that target.
    local targetValue = tonumber(GetWorkaroundSettings().savedBrightness)

    if targetValue == nil then
        PrintStatus(
            "ERROR: No brightness value has been saved. Use 'Save Current Brightness' first.",
            "FFAA33"
        )
        return
    end

    local beforeValue = ReadLiveBrightness()
    if beforeValue == nil then
        PrintStatus(string.format(
            "ERROR: Could not read ESO's current graphics gamma setting. Addon target: %g.",
            targetValue
        ), "FF5555")
        return
    end

    if math.abs(beforeValue - targetValue) < 0.01 then
        PrintStatus(string.format(
            "Brightness already matches the addon setting: %g.",
            targetValue
        ))
        return
    end

    if not SetSetting then
        PrintStatus(string.format(
            "ERROR: SetSetting is unavailable. ESO: %g; addon target: %g.",
            beforeValue,
            targetValue
        ), "FF5555")
        return
    end

    local setSuccess, setError = pcall(
        SetSetting,
        GAMMA_SETTING_TYPE,
        GAMMA_SETTING_ID,
        tostring(targetValue)
    )

    if not setSuccess then
        PrintStatus(string.format(
            "ERROR: SetSetting could not apply addon target %g: %s",
            targetValue,
            tostring(setError)
        ), "FF5555")
        return
    end

    if not ApplySettings then
        PrintStatus(string.format(
            "ERROR: SetSetting accepted target %g, but ApplySettings is unavailable. ESO before: %g.",
            targetValue,
            beforeValue
        ), "FF5555")
        return
    end

    local applySuccess, applyError = pcall(ApplySettings)
    if not applySuccess then
        PrintStatus(string.format(
            "ERROR: ApplySettings failed for addon target %g: %s",
            targetValue,
            tostring(applyError)
        ), "FF5555")
        return
    end

    local afterValue = ReadLiveBrightness()
    if afterValue == nil then
        PrintStatus(string.format(
            "ApplySettings returned for addon target %g, but the resulting graphics gamma setting could not be read (before: %g).",
            targetValue,
            beforeValue
        ), "FFAA33")
        return
    end

    if math.abs(afterValue - targetValue) < 0.01 then
        PrintStatus(string.format(
            "Brightness changed to the addon setting: %g (before: %g; after: %g).",
            targetValue,
            beforeValue,
            afterValue
        ))
    else
        PrintStatus(string.format(
            "Brightness did not reach the addon setting. Target: %g; before: %g; after: %g.",
            targetValue,
            beforeValue,
            afterValue
        ), "FFAA33")
    end
end

local function OnPlayerActivated()
    if activatedThisSession then
        return
    end
    activatedThisSession = true

    local settings = GetWorkaroundSettings()
    if not settings.enabled then
        return
    end

    zo_callLater(RestoreSavedBrightness, 1000)
end

function BRIGHTNESS.Initialize()
    EVENT_MANAGER:RegisterForEvent(
        "ESOAddonTestingBrightness",
        EVENT_PLAYER_ACTIVATED,
        OnPlayerActivated
    )
end
