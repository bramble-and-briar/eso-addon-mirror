-- Addon initialization and module startup.
CSIT = CSIT or {}
CSIT.Bootstrap = CSIT.Bootstrap or {}

function CSIT.Bootstrap.Initialize()
    CSIT.Settings.Initialize()
    CSIT.SettingsMenu.Initialize()
    CSIT.Logger.Debug("Starting CSIT " .. CSIT.version .. ".")
    CSIT.TextureRedirects.Initialize()
    CSIT.Logger.Debug("Initialization complete.")
end
