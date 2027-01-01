-- Persistent account-wide settings.

CSIT = CSIT or {}
CSIT.Settings = CSIT.Settings or {}

local DEFAULTS = {
    debugMode = false,
}

local savedVariables

function CSIT.Settings.Initialize()
    if savedVariables then
        return
    end

    savedVariables = ZO_SavedVars:NewAccountWide(
        "CSITSavedVariables",
        1,
        nil,
        DEFAULTS
    )
end

function CSIT.Settings.IsDebugEnabled()
    return savedVariables ~= nil and savedVariables.debugMode == true
end

function CSIT.Settings.SetDebugMode(enabled)
    if not savedVariables then
        return
    end

    savedVariables.debugMode = enabled == true

    if savedVariables.debugMode then
        CSIT.Logger.Debug("Debug Mode enabled.")
    end
end
