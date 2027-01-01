-- Console settings panel powered by LibHarvensAddonSettings.

CSIT = CSIT or {}
CSIT.SettingsMenu = CSIT.SettingsMenu or {}

function CSIT.SettingsMenu.Initialize()
    if CSIT.SettingsMenu.initialized then
        return
    end

    local library = LibHarvensAddonSettings
    if not library then
        CSIT.Logger.Debug("LibHarvensAddonSettings is unavailable; settings panel was not created.")
        return
    end

    local panel = library:AddAddon("Custom Skill Icon Testing", {
        allowDefaults = true,
        allowRefresh = true,
    })

    if not panel then
        CSIT.Logger.Debug("Unable to create the settings panel.")
        return
    end

    panel:AddSetting({
        type = library.ST_CHECKBOX,
        label = "Debug Mode",
        tooltip = "Enable diagnostic messages when ESO's debug output function is available.",
        getFunction = function()
            return CSIT.Settings.IsDebugEnabled()
        end,
        setFunction = function(value)
            CSIT.Settings.SetDebugMode(value)
        end,
        default = false,
    })

    CSIT.SettingsMenu.initialized = true
    CSIT.Logger.Debug("Settings panel initialized.")
end
